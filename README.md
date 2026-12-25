# SIYA SOLARONE — GitHub Pages App Download Website

Official download portal for **SIYA SOLARONE** (*Smart Solar Business Management*, Developed & Owned By **SIYA INFOTECH**).

## Structure

```text
website/
  index.html
  style.css
  script.js
  release.json
  privacy.html
  terms.html
  assets/
    logo.png
    app-preview.png
```

## Updating a New APK Release (Single File)

Edit only `release.json` (or publish a new GitHub Release with a signed `.apk` asset / update `app_update_settings` in Super Admin Panel):

- `githubRepo`: `"<owner>/<repo>"` (enables live fetch from `https://api.github.com/repos/<owner>/<repo>/releases/latest`)
- `latestVersion` / `minimumSupportedVersion` / `versionCode`
- `apkDownloadUrl`: Official HTTPS GitHub Release `.apk` URL (used if GitHub API is offline or rate-limited)
- `releaseDate` / `apkSize` / `releaseNotes`
- `support`: `phone`, `email`, `whatsapp`

## Deploying to GitHub Pages

1. Push the contents of `website/` to the root of your GitHub repository (or to `docs/` / `gh-pages` branch).
2. Open **Repository → Settings → Pages** and select the branch & folder (`/` root or `/docs`).
3. Ensure **Enforce HTTPS** is enabled.
4. Attach your signed `app-release.apk` (rename e.g. `SiyaSolarOne-v1.0.0.apk`) under **GitHub → Releases → Publish Release**.
