# SIYA SOLARONE — GitHub Pages App Download Website

Official download portal for **SIYA SOLARONE** (*Smart Solar Business Management*, Developed & Owned By **SIYA INFOTECH**).

- **GitHub Repository:** https://github.com/siyainfotechsolar/siyaone
- **Download Website URL (GitHub Pages):** https://siyainfotechsolar.github.io/siyaone/
- **Latest Release APK URL:** https://github.com/siyainfotechsolar/siyaone/releases/latest/download/SiyaSolarOne-v1.0.0.apk

## Updating a New APK Release (Single File)

Edit only `release.json` (or publish a new GitHub Release with a signed `.apk` asset / update `app_update_settings` in Super Admin Panel):

- `githubRepo`: `"siyainfotechsolar/siyaone"`
- `latestVersion` / `minimumSupportedVersion` / `versionCode`
- `apkDownloadUrl`: Official HTTPS GitHub Release `.apk` URL
- `releaseDate` / `apkSize` / `releaseNotes`
- `support`: `phone`, `email`, `whatsapp`

## Deploying to GitHub Pages

1. Push the repository to `https://github.com/siyainfotechsolar/siyaone.git`:
   ```bash
   git push -u origin master
   ```
2. Open **GitHub → Repository → Settings → Pages** and select **Source: GitHub Actions** (the included `.github/workflows/pages.yml` automatically deploys `website/` to `https://siyainfotechsolar.github.io/siyaone/`).
3. Ensure **Enforce HTTPS** is enabled.
4. Go to **Releases → Draft a new release** (tag `v1.0.0`), attach `SiyaSolarOne-v1.0.0.apk` (from `build/app/outputs/flutter-apk/app-release.apk`), and publish!
