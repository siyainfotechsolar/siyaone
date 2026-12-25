import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function jsonResponse(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      ...corsHeaders,
      "Content-Type": "application/json",
    },
  });
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
    if (!supabaseUrl || !anonKey || !serviceRoleKey) {
      return jsonResponse({ error: "Server configuration missing." }, 500);
    }

    const authHeader = req.headers.get("Authorization") ?? "";
    if (!authHeader.startsWith("Bearer ")) {
      return jsonResponse({ error: "Missing authorization token." }, 401);
    }

    const callerClient = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authHeader } },
    });
    const {
      data: { user: caller },
      error: authErr,
    } = await callerClient.auth.getUser();
    if (authErr || !caller) {
      return jsonResponse({ error: "Invalid user session." }, 401);
    }

    const adminClient = createClient(supabaseUrl, serviceRoleKey);
    const { data: callerRow, error: roleErr } = await adminClient
      .from("app_users")
      .select("id, email, role, status")
      .eq("id", caller.id)
      .maybeSingle();

    if (
      roleErr ||
      !callerRow ||
      callerRow.role !== "super_admin" ||
      callerRow.status !== "active"
    ) {
      return jsonResponse(
        { error: "Only active Super Admin can register Sub Vendors." },
        403,
      );
    }

    const body = await req.json();
    const businessName = String(body.business_name ?? "").trim();
    const ownerName = String(body.owner_name ?? "").trim();
    const mobile = String(body.mobile ?? "").trim();
    const email = String(body.email ?? "").trim().toLowerCase();
    const address = String(body.address ?? "").trim();
    const gstin = String(body.gstin ?? "").trim().toUpperCase();
    const password = String(body.password ?? "");
    const initialStatus = body.status === "pending" ? "pending" : "active";
    const planId = body.plan_id ? String(body.plan_id) : null;
    const planName = String(body.plan_name ?? "").trim();
    const price = Number(body.price ?? 0) || 0;
    const durationDays = Number(body.duration_days ?? 0) || 0;
    const paymentMode = String(body.payment_mode ?? "UPI").trim();
    const referenceNote = String(body.reference_note ?? "").trim();

    if (!businessName || !ownerName || !mobile || !email || password.length < 6) {
      return jsonResponse(
        {
          error:
            "Business name, owner name, mobile, valid email, and password (min 6 chars) are required.",
        },
        400,
      );
    }

    const { data: created, error: createErr } =
      await adminClient.auth.admin.createUser({
        email,
        password,
        email_confirm: true,
        user_metadata: {
          business_name: businessName,
          owner_name: ownerName,
          mobile,
          address,
          gstin,
        },
      });

    if (createErr || !created.user) {
      return jsonResponse(
        { error: createErr?.message ?? "Could not create Sub Vendor user." },
        400,
      );
    }

    const vendorId = created.user.id;
    const now = new Date();

    if (initialStatus !== "pending") {
      await adminClient
        .from("app_users")
        .update({
          status: initialStatus,
          status_reason: "Registered by Super Admin",
          updated_at: now.toISOString(),
        })
        .eq("id", vendorId);
    }

    if (durationDays > 0 && planName) {
      const expiry = new Date(
        now.getTime() + durationDays * 24 * 60 * 60 * 1000,
      );
      const { data: subRow } = await adminClient
        .from("subscriptions")
        .insert({
          vendor_id: vendorId,
          plan_id: planId,
          plan_name: planName,
          price,
          start_date: now.toISOString(),
          expiry_date: expiry.toISOString(),
          status: planName.toLowerCase().includes("trial") ? "trial" : "active",
          notes: "Created during Super Admin registration",
        })
        .select("id")
        .single();

      if (price > 0) {
        await adminClient.from("subscription_payments").insert({
          vendor_id: vendorId,
          subscription_id: subRow?.id ?? null,
          plan_name: planName,
          amount: price,
          payment_date: now.toISOString(),
          payment_mode: paymentMode,
          reference_note: referenceNote,
        });
      }
    }

    await adminClient.from("audit_logs").insert({
      actor_id: callerRow.id,
      actor_email: callerRow.email,
      action: "create_sub_vendor",
      target_type: "app_users",
      target_id: vendorId,
      details: {
        business_name: businessName,
        owner_name: ownerName,
        email,
        status: initialStatus,
        plan_name: planName || null,
      },
    });

    return jsonResponse({
      ok: true,
      vendor_id: vendorId,
      email,
      status: initialStatus,
    });
  } catch (err) {
    return jsonResponse(
      { error: err instanceof Error ? err.message : String(err) },
      500,
    );
  }
});
