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

function normalizeMobile(raw: string): string {
  const digits = raw.replace(/[^0-9]/g, "");
  if (digits.length === 12 && digits.startsWith("91")) {
    return digits.slice(2);
  }
  if (digits.length === 11 && digits.startsWith("0")) {
    return digits.slice(1);
  }
  return digits;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed." }, 405);
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
    if (!supabaseUrl || !anonKey || !serviceRoleKey) {
      return jsonResponse({ error: "Server configuration missing." }, 500);
    }

    const body = await req.json();
    const normalizedMobile = normalizeMobile(String(body.mobile ?? "").trim());
    const password = String(body.password ?? "");

    if (normalizedMobile.length !== 10 || !password) {
      return jsonResponse(
        { error: "Enter a valid 10-digit mobile number and password." },
        400,
      );
    }

    const adminClient = createClient(supabaseUrl, serviceRoleKey);

    const { data: userRows, error: userErr } = await adminClient
      .from("app_users")
      .select("id, email, mobile")
      .neq("mobile", "");

    if (userErr) {
      return jsonResponse({ error: "Unable to verify mobile login." }, 500);
    }

    const matchedById = new Map<string, string>();
    for (const row of userRows ?? []) {
      const candidate = normalizeMobile(String(row.mobile ?? ""));
      const email = String(row.email ?? "").trim();
      if (candidate === normalizedMobile && email) {
        matchedById.set(String(row.id), email);
      }
    }

    if (matchedById.size === 0) {
      const { data: profileRows, error: profileErr } = await adminClient
        .from("vendor_profiles")
        .select("vendor_id, email, mobile")
        .neq("mobile", "");

      if (!profileErr) {
        for (const row of profileRows ?? []) {
          const candidate = normalizeMobile(String(row.mobile ?? ""));
          const email = String(row.email ?? "").trim();
          if (candidate === normalizedMobile && email) {
            matchedById.set(String(row.vendor_id), email);
          }
        }
      }
    }

    if (matchedById.size === 0) {
      return jsonResponse(
        { error: "Invalid mobile number or password." },
        401,
      );
    }

    if (matchedById.size > 1) {
      return jsonResponse(
        {
          error:
            "Multiple accounts are linked to this mobile number. Please sign in with your email address.",
        },
        409,
      );
    }

    const [matchedEmail] = matchedById.values();
    const authClient = createClient(supabaseUrl, anonKey);
    const { data: authData, error: signInErr } =
      await authClient.auth.signInWithPassword({
        email: matchedEmail,
        password,
      });

    if (signInErr || !authData.session) {
      return jsonResponse(
        { error: "Invalid mobile number or password." },
        401,
      );
    }

    return jsonResponse({
      access_token: authData.session.access_token,
      refresh_token: authData.session.refresh_token,
      expires_in: authData.session.expires_in,
      token_type: authData.session.token_type,
      user: authData.user,
    });
  } catch (err) {
    return jsonResponse(
      { error: err instanceof Error ? err.message : String(err) },
      500,
    );
  }
});
