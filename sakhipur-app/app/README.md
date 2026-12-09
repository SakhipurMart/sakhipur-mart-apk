# Sakhipur Mart — Customer Android App (Flutter)

Package `com.sakhipurbazar.app` · Firebase project `sakhipur-mart` · Bangla + English · Cash on Delivery.

> **Status:** the app source is complete, but it has **not been compiled yet** (the build sandbox had no access to
> Flutter/Google servers). The first build may show a few small compile errors; send them to Claude and they get fixed fast.

## What is in the app
Login (email or phone + password), register with 6-digit email OTP, forgot password, Google sign-in (asks phone after) ·
Home (area chip, search, auto banners, categories, featured shops, popular products) · Categories · Search ·
Shop page with category tabs · Product page with image gallery · Cart with coupon, min-order warning, delivery charge by area ·
Checkout (COD) · Addresses (Area → Village → Building from admin list or typed, optional Google Map pin) ·
Order list with tabs, live timeline, rider call, tracking map · Notifications inbox + push · Profile, language switch,
support call/WhatsApp, logout, delete account · Maintenance / service-closed banners from admin settings.

## Build the APK (easiest: GitHub, free, no installs)
1. Create a **private** GitHub repository and upload this whole folder (including `android/app/google-services.json`).
2. In the repo: **Settings → Secrets and variables → Actions**, add:
   - Recommended: `KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD` (see "Signing" below).
3. Open the **Actions** tab → *Build Android APK* → **Run workflow**.
4. After ~6 minutes download the `sakhipur-mart-apk` artifact. Use the `arm64-v8a` APK for almost all phones.

### Build on your own PC instead
```
flutter pub get
flutter build apk --release --split-per-abi \
  --dart-define=API_BASE_URL=https://YOUR-ADMIN-SITE.vercel.app \
```
For GitHub builds, add a repository **variable** (not secret) named `API_BASE_URL` once the admin/API site is live.

## One-time Firebase / Google setup
1. **Authentication** → enable *Email/Password* and *Google*.
2. **SHA-1 / SHA-256**: Project settings → your Android app → *Add fingerprint*. Needed for Google sign-in.
   Use the fingerprint of the key that signs the APK. Debug-signed CI builds will NOT work with Google sign-in, so set up a release keystore:
   `keytool -genkey -v -keystore release.keystore -alias sakhipur -keyalg RSA -keysize 2048 -validity 10000`
   then `base64 -w0 release.keystore` → `KEYSTORE_BASE64` secret. Keep the keystore safe; losing it means you cannot update the app.
3. After adding SHA keys, **re-download `google-services.json`** (it will then contain the Android OAuth client) and replace `android/app/google-services.json`.
4. **Firestore**: create the database, paste `firebase/firestore.rules` into Rules and `firestore.indexes.json` into Indexes (or `firebase deploy --only firestore`).
5. **Cloud Messaging** is on by default. **App Check** (Play Integrity): enable once the app is on Play.
6. **Google Maps**: enable *Maps SDK for Android*, create a key, restrict it to package `com.sakhipurbazar.app` + your SHA-1.
7. Also restrict the Firebase API key in Google Cloud Console to the same package + SHA-1.
8. Add demo data: see `firebase/seed-example.json`, or wait for the Admin Panel (next step).

## What is still needed for the app to be fully usable
The app reads the catalogue straight from Firestore, but **sign-up, OTP, phone login, coupons, order placing and cancel go through the server API**
described in `docs/API_CONTRACT.md`. That API is built together with the **Admin Panel** (next deliverable). Until it exists:
the app shows the catalogue, but registration and ordering will show "No internet connection".
Set the real address with `--dart-define=API_BASE_URL=...` (default `https://CHANGE-ME.vercel.app` in `lib/core/config.dart`).

## Notes
- Prices in the cart are previews. The server recalculates everything when the order is placed.
- Images are loaded by URL only (cached on device). No Firebase Storage is used.
- Keep `google-services.json` and keystores out of public repositories.
- iOS, rider app and merchant panel are intentionally not included yet.
