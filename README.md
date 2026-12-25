# MediCare – Smart Medicine Reminder

**MediCare** is a zero-cost, cross-platform Medicine Reminder application for **Android** and **Responsive Web** built with **Flutter**, **Riverpod**, **GoRouter**, **Firebase Authentication**, and **Cloud Firestore**.

- **Live Website:** https://medicare-web-154444889491.asia-east1.run.app
- **Download Page:** https://medicare-web-154444889491.asia-east1.run.app/download.html
- **Privacy Policy:** https://medicare-web-154444889491.asia-east1.run.app/privacy.html

> **Medical Disclaimer:** MediCare is a personal reminder and tracking tool only. It does not provide medical advice, diagnosis, or treatment, and never recommends medicines or dosage changes.

---

## Architecture & Folder Structure

```text
medicare/
├── lib/
│   ├── main.dart                     # Firebase init, offline persistence, notifications
│   ├── firebase_options.dart         # Firebase config (ascendant-firmament-t4flp, medicare-db)
│   ├── app/                          # AppTheme, GoRouter, Riverpod providers
│   ├── core/                         # Disclaimers, FirestoreErrorInfo, OCR, Voice, Notifications, ResponsiveShell
│   └── features/                     # auth, onboarding, dashboard, medicines, reminders, family_care, settings
├── web/
│   ├── index.html                    # SEO & Open Graph metadata
│   ├── download.html                 # Public Android APK download & feature page
│   ├── privacy.html                  # Privacy Policy & Medical Disclaimer
│   ├── robots.txt                    # Search engine crawl rules
│   └── sitemap.xml                   # Sitemap for Google Search Console
├── android/                          # Release signing (key.properties), permissions, boot receiver, icons
├── .github/workflows/release.yml     # CI/CD: analyze, test, Web + APK/AAB build, GitHub Release
├── firebase.json                     # Firebase Hosting & Firestore Spark config
├── firestore.rules                   # Audited (5/5) least-privilege security rules
├── firestore.indexes.json            # Composite indexes
└── firebase-blueprint.json           # Data model blueprint
```

---

## Firebase & Free-Tier Configuration

- **Project ID:** `ascendant-firmament-t4flp` (Free Starter / Spark Tier — no billing attached)
- **Firestore Database:** `medicare-db` (Enterprise, free-tier-limited, `asia-east1`)
- **Authentication:** Firebase Auth (Google Sign-In, Email/Password, Apple where supported)

### Free-Tier Usage Limits to Keep in Mind
- **Cloud Firestore (Free Tier):** 50K reads/day, 20K writes/day, 20K deletes/day, 1 GiB storage.
- **Firebase Hosting (Spark Plan):** 10 GB storage, 360 MB/day transfer.
- **GitHub Free:** Unlimited public repositories, 2,000 GitHub Actions minutes/month, public GitHub Releases.

---

## Android Signing & Keystore Backup

**Never commit `android/app/upload-keystore.jks` or `android/key.properties` to GitHub.** Both are excluded in `.gitignore`.

1. **Back up your keystore:** Store a copy of `android/app/upload-keystore.jks` and `android/key.properties` in a secure password manager or encrypted offline backup. Losing this key prevents signing future updates with the same signature.
2. **Local Android Builds:**
   ```bash
   flutter build apk --release
   flutter build appbundle --release
   ```
   Outputs:
   - `build/app/outputs/flutter-apk/app-release.apk`
   - `build/app/outputs/bundle/release/app-release.aab`

---

## GitHub Actions Secrets

To enable signed Android APK/AAB builds in `.github/workflows/release.yml`, add these repository secrets in **GitHub → Settings → Secrets and variables → Actions**:
- `KEYSTORE_BASE64`: Base64-encoded `android/app/upload-keystore.jks` (`base64 -w0 android/app/upload-keystore.jks`)
- `KEY_PROPERTIES`: Contents of `android/key.properties`

---

## Google Search Console Setup

1. Open [Google Search Console](https://search.google.com/search-console) and add a **URL prefix** property:
   `https://medicare-web-154444889491.asia-east1.run.app`
2. Verify ownership using the **HTML tag** method (add the `<meta name="google-site-verification" ...>` tag to `web/index.html` and redeploy).
3. In Search Console → **Sitemaps**, submit:
   `https://medicare-web-154444889491.asia-east1.run.app/sitemap.xml`

*(Note: Google Search Console allows indexing, though search ranking and crawl timing are determined by Google.)*

---

## Publishing Future Updates at Zero Cost

1. Make your code changes and run `flutter analyze --no-fatal-infos && flutter test`.
2. Update `version:` in `pubspec.yaml` (e.g. `1.0.1+2`).
3. Commit & push to `main`, then create and push a version tag:
   ```bash
   git tag v1.0.1
   git push origin main --tags
   ```
4. GitHub Actions automatically builds and attaches `app-release.apk` to the new GitHub Release (so `/download.html`'s `releases/latest/download/app-release.apk` link stays up to date automatically).
5. Rebuild and redeploy the web app (`flutter build web --release`, then redeploy to Cloud Run or `firebase deploy --only hosting`).
