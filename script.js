(function () {
  'use strict';

  var navToggle = document.getElementById('navToggle');
  var mainNav = document.getElementById('mainNav');

  if (navToggle && mainNav) {
    navToggle.addEventListener('click', function () {
      var expanded = navToggle.getAttribute('aria-expanded') === 'true';
      navToggle.setAttribute('aria-expanded', String(!expanded));
      mainNav.classList.toggle('open', !expanded);
    });

    mainNav.querySelectorAll('a').forEach(function (link) {
      link.addEventListener('click', function () {
        navToggle.setAttribute('aria-expanded', 'false');
        mainNav.classList.remove('open');
      });
    });
  }

  function isValidHttpsUrl(url) {
    return typeof url === 'string' && /^https:\/\/.+/i.test(url.trim());
  }

  function formatDateDisplay(raw) {
    if (!raw) return 'Not available';
    var parsed = new Date(raw);
    if (isNaN(parsed.getTime())) return String(raw);
    return parsed.toLocaleDateString('en-IN', {
      day: '2-digit',
      month: 'short',
      year: 'numeric'
    });
  }

  function formatBytesToMb(bytes) {
    var num = Number(bytes);
    if (!num || num <= 0) return '';
    return (num / (1024 * 1024)).toFixed(1) + ' MB';
  }

  function parseNotesList(raw) {
    if (Array.isArray(raw)) {
      return raw.map(String).filter(function (s) { return s.trim().length > 0; });
    }
    if (typeof raw === 'string' && raw.trim().length > 0) {
      return raw
        .split(/\r?\n/)
        .map(function (line) { return line.replace(/^[-*•]\s*/, '').trim(); })
        .filter(function (line) { return line.length > 0; });
    }
    return [];
  }

  function setBindings(key, value) {
    document.querySelectorAll('[data-bind="' + key + '"]').forEach(function (el) {
      el.textContent = value;
    });
  }

  function renderNotes(notes) {
    var list = document.getElementById('releaseNotesList');
    if (!list) return;
    list.innerHTML = '';
    var items = notes.length > 0 ? notes : ['Initial stable release of SIYA SOLARONE.'];
    items.forEach(function (text) {
      var li = document.createElement('li');
      li.textContent = text;
      list.appendChild(li);
    });
  }

  function renderSupport(support) {
    var phone = (support && support.phone ? String(support.phone) : '').trim();
    var email = (support && support.email ? String(support.email) : '').trim();
    var whatsapp = (support && support.whatsapp ? String(support.whatsapp) : '').trim();

    var phoneVal = document.getElementById('supportPhoneValue');
    var phoneLink = document.getElementById('supportPhoneLink');
    if (phoneVal && phoneLink) {
      if (phone) {
        phoneVal.textContent = phone;
        phoneLink.href = 'tel:' + phone.replace(/[^\d+]/g, '');
        phoneLink.hidden = false;
      } else {
        phoneVal.textContent = 'Pending Configuration';
        phoneLink.hidden = true;
      }
    }

    var emailVal = document.getElementById('supportEmailValue');
    var emailLink = document.getElementById('supportEmailLink');
    if (emailVal && emailLink) {
      if (email) {
        emailVal.textContent = email;
        emailLink.href = 'mailto:' + encodeURIComponent(email);
        emailLink.hidden = false;
      } else {
        emailVal.textContent = 'Pending Configuration';
        emailLink.hidden = true;
      }
    }

    var waVal = document.getElementById('supportWhatsappValue');
    var waLink = document.getElementById('supportWhatsappLink');
    if (waVal && waLink) {
      var digits = whatsapp.replace(/\D/g, '');
      if (digits.length >= 10) {
        var waNum = digits.length === 10 ? '91' + digits : digits;
        waVal.textContent = whatsapp;
        waLink.href = 'https://wa.me/' + waNum + '?text=' + encodeURIComponent('Hello Siya Infotech Support, I need help with SIYA SOLARONE.');
        waLink.hidden = false;
      } else {
        waVal.textContent = 'Pending Configuration';
        waLink.hidden = true;
      }
    }
  }

  function showNotice(message) {
    var notice = document.getElementById('releaseFallbackNotice');
    if (!notice) return;
    if (message) {
      notice.textContent = message;
      notice.hidden = false;
    } else {
      notice.hidden = true;
    }
  }

  function applyState(state) {
    var ver = String(state.latestVersion || '1.0.0').replace(/^v/i, '');
    var minVer = String(state.minimumSupportedVersion || '1.0.0').replace(/^v/i, '');

    setBindings('appName', state.appName || 'SIYA SOLARONE');
    setBindings('latestVersion', ver);
    setBindings('latestVersionBadge', 'v' + ver);
    setBindings('minimumSupportedVersion', 'v' + minVer);
    setBindings('platform', state.platform || 'Android 7.0+ (APK)');
    setBindings('apkSize', state.apkSize || 'Not specified');
    setBindings('releaseDate', formatDateDisplay(state.releaseDate));

    renderNotes(parseNotesList(state.releaseNotes));
    renderSupport(state.support || {});

    var badge = document.getElementById('releaseSourceBadge');
    if (badge) {
      badge.textContent = state.sourceLabel || 'Release Config';
      badge.classList.toggle('status-fallback', Boolean(state.isFallback));
    }

    var ghBtn = document.getElementById('githubReleaseLink');
    if (ghBtn) {
      if (isValidHttpsUrl(state.releasePageUrl)) {
        ghBtn.href = state.releasePageUrl.trim();
        ghBtn.hidden = false;
      } else {
        ghBtn.hidden = true;
      }
    }

    var hasApk = isValidHttpsUrl(state.apkDownloadUrl);
    document.querySelectorAll('.js-apk-download').forEach(function (btn) {
      if (hasApk) {
        btn.href = state.apkDownloadUrl.trim();
        btn.setAttribute('target', '_blank');
        btn.classList.remove('btn-disabled');
        btn.removeAttribute('aria-disabled');
        btn.onclick = null;
      } else {
        btn.href = '#download';
        btn.removeAttribute('target');
        btn.classList.add('btn-disabled');
        btn.setAttribute('aria-disabled', 'true');
        btn.onclick = function (e) {
          e.preventDefault();
          var target = document.getElementById('download');
          if (target) target.scrollIntoView({ behavior: 'smooth' });
          showNotice('Official GitHub Releases APK link is not published yet. Configure "githubRepo" or "apkDownloadUrl" in release.json (or via Siya Infotech Admin Panel).');
        };
      }
    });
  }

  async function fetchSupabaseRelease(cfg) {
    var supa = cfg && cfg.supabasePublicEndpoint;
    if (!supa || !isValidHttpsUrl(supa.url) || !supa.publishableKey) {
      return null;
    }
    var endpoint = supa.url.replace(/\/$/, '') +
      '/rest/v1/app_update_settings?select=latest_version,minimum_supported_version,apk_download_url,release_notes,release_date,support_phone,support_email,support_whatsapp&limit=1';
    var res = await fetch(endpoint, {
      headers: {
        apikey: supa.publishableKey,
        Authorization: 'Bearer ' + supa.publishableKey
      }
    });
    if (!res.ok) return null;
    var rows = await res.json();
    if (!Array.isArray(rows) || rows.length === 0) return null;
    return rows[0];
  }

  async function fetchGitHubLatestRelease(repoSlug) {
    if (typeof repoSlug !== 'string' || !/^[^/\s]+\/[^/\s]+$/.test(repoSlug.trim())) {
      return null;
    }
    var res = await fetch(
      'https://api.github.com/repos/' + repoSlug.trim() + '/releases/latest',
      { headers: { Accept: 'application/vnd.github+json' } }
    );
    if (!res.ok) {
      throw new Error('GitHub API status ' + res.status);
    }
    return res.json();
  }

  async function init() {
    var state = {
      appName: 'SIYA SOLARONE',
      platform: 'Android 7.0+ (APK)',
      latestVersion: '1.0.0',
      minimumSupportedVersion: '1.0.0',
      releaseDate: '2026-12-25',
      apkSize: '65.6 MB',
      githubRepo: '',
      apkDownloadUrl: '',
      releasePageUrl: '',
      releaseNotes: [],
      support: {},
      sourceLabel: 'Release Manifest',
      isFallback: false
    };

    try {
      var cfgRes = await fetch('release.json', { cache: 'no-store' });
      if (cfgRes.ok) {
        var cfg = await cfgRes.json();
        Object.assign(state, cfg);
      }
    } catch (_) {
      state.isFallback = true;
      state.sourceLabel = 'Offline Fallback';
    }

    // Check Super Admin Panel live settings (public app_update_settings)
    try {
      var supaData = await fetchSupabaseRelease(state);
      if (supaData) {
        if (supaData.latest_version) state.latestVersion = supaData.latest_version;
        if (supaData.minimum_supported_version) state.minimumSupportedVersion = supaData.minimum_supported_version;
        if (supaData.release_date) state.releaseDate = supaData.release_date;
        if (supaData.release_notes) state.releaseNotes = supaData.release_notes;
        if (isValidHttpsUrl(supaData.apk_download_url)) {
          state.apkDownloadUrl = supaData.apk_download_url;
        }
        state.support = {
          phone: supaData.support_phone || (state.support && state.support.phone) || '',
          email: supaData.support_email || (state.support && state.support.email) || '',
          whatsapp: supaData.support_whatsapp || (state.support && state.support.whatsapp) || ''
        };
      }
    } catch (_) {
      // Non-fatal; continue to GitHub Releases or release.json
    }

    // Check GitHub Releases API when githubRepo ("owner/repo") is configured
    if (state.githubRepo && state.githubRepo.trim().length > 0) {
      try {
        var release = await fetchGitHubLatestRelease(state.githubRepo);
        if (release && !release.draft && !release.prerelease) {
          var assets = Array.isArray(release.assets) ? release.assets : [];
          var apkAsset = assets.find(function (a) {
            return a && typeof a.name === 'string' && a.name.toLowerCase().endsWith('.apk');
          });
          if (release.tag_name) state.latestVersion = release.tag_name;
          if (release.published_at) state.releaseDate = release.published_at;
          if (release.body) state.releaseNotes = release.body;
          if (release.html_url) state.releasePageUrl = release.html_url;
          if (apkAsset && isValidHttpsUrl(apkAsset.browser_download_url)) {
            state.apkDownloadUrl = apkAsset.browser_download_url;
            state.apkSize = formatBytesToMb(apkAsset.size) || state.apkSize;
            state.sourceLabel = 'GitHub Releases Live';
            state.isFallback = false;
            showNotice('');
          } else {
            state.sourceLabel = 'Release Found (No APK Asset)';
            state.isFallback = true;
            showNotice('Latest GitHub release does not have a signed .apk asset attached yet.');
          }
        }
      } catch (_) {
        state.sourceLabel = 'Cached Release Info';
        state.isFallback = true;
        showNotice('Live GitHub Releases API is temporarily unavailable. Showing maintained release configuration.');
      }
    } else if (!isValidHttpsUrl(state.apkDownloadUrl)) {
      state.sourceLabel = 'Awaiting Release URL';
      state.isFallback = true;
      showNotice('Official GitHub repository and release APK URL are awaiting configuration in release.json.');
    }

    applyState(state);
  }

  init();
})();
