# MGO Merchant Hub

Merchant app for My Gold Online: manage jewellery listings, enquiries and a
customer book, and see views, touches and contacts.

The app has two modes, chosen when it is built:

| Mode | What it does |
|---|---|
| **Sample** (default) | Made-up data on the phone. No server, no SMS, nothing stored |
| **Live** | Phone sign-in by SMS (MSG91 if chosen in the admin panel, otherwise Firebase) and the MGO backend (`Backend/`, `/api/v1/merchant`) |

Sample product photos and shortcut icons are cropped or resized from the MGO
artwork in `Customer-Mobile/assets`. The silver and platinum photos are the same
pictures with the colour removed. They are low resolution and look soft when
large; they are placeholders, not real stock.

## Run

```bash
flutter pub get
flutter run
```

Requires Flutter 3.44 or later. iOS 15 or later.

For an Android debug APK for current phones (written to
`build/app/outputs/flutter-apk/app-debug.apk`):

```bash
flutter build apk --debug --target-platform android-arm64
```

## Try it

1. On sign-in, tap **Use a sample account** and pick `+91 90000 00001`.
2. Enter the sample code `123456`.

Other sample accounts show the pending, rejected, suspended and deactivated
screens. Any other number shows "Not a merchant yet".

**Profile → Settings → Sample data scenarios** switches between a normal
merchant, a new merchant, slow network, offline, server errors, failing
reports, an expired plan and pending KYC.

## What is in it

| Area | Screens |
|---|---|
| Sign-in | Splash, sign in, business registration with documents, OTP, account status |
| Home | Views chart, metric tiles, listing status, shortcuts, top listings, follow-ups |
| Listings | Search, filter, sort, detail, status actions, create and edit, photos |
| Reports | Date presets and custom range, categories, ranking, low engagement, listing analytics |
| Customers | Enquiries with status, notes and follow-ups; customer book |
| Account | Notifications, profile, store QR, identity documents, plan purchase and usage, settings, support requests and MGO's replies, privacy policy and terms, account deletion |

## Code layout

```
lib/
  app/       theme, router, tab shell
  core/      models, business rules, formatting, paging
  data/      repository interfaces, sample implementations, providers
  features/  one folder per area
  shared/    widgets and charts
```

Screens use the interfaces in `lib/data/repositories/repositories.dart`.
`lib/data/providers/repository_providers.dart` chooses the sample
(`lib/data/mock/`) or server (`lib/data/http/`) implementation.

## Live mode

### On this Mac, with made-up data

Needs PostgreSQL 17 with PostGIS, and the Firebase CLI. This rebuilds the local
**test** database, starts the API and the Firebase Auth emulator, and runs your
command; both stop when it ends. No real data or SMS is involved.

```bash
cd ../Backend
scripts/local/with-server.sh "cd ../Merchant-App && flutter run \
  --dart-define=APP_MODE=live \
  --dart-define=API_BASE_URL=http://127.0.0.1:5099/api/v1 \
  --dart-define=FIREBASE_EMULATOR=127.0.0.1:9099"
```

Sign in with `90000 00001`. To try registration, sign in with a number that
has no account, such as `90000 00088`, then approve it in the admin panel under
**Merchant Requests**. A customer's number (`90000 00010`) is refused.

The app asks which sign-in method the admin panel has chosen (Settings, OTP /
SMS) each time a code is requested. Unless it is MSG91, merchants sign in
through Firebase, here the emulator: the default OTP offered to customers never
applies to merchants. The code is printed by the emulator (and listed at
`http://127.0.0.1:9099/emulator/v1/projects/demo-mgo-merchant/verificationCodes`).

On an Android emulator use `10.0.2.2` instead of `127.0.0.1`.

### With the real Firebase project

1. Android is `com.mgo.merchant` and its `google-services.json` is in
   `android/app/`. iOS is `com.mygoldonline.merchant` (Apple identifier "MGO Merchant").
   `GoogleService-Info.plist` is in `ios/Runner/` and on the Runner target.
2. iOS phone sign-in uses the encoded app id
   `app-1-892491148110-ios-8c598356bdccfb7219cc1f` in `CFBundleURLSchemes`.
   **Without it the app closes when the merchant asks for a code.** Upload an Apple push key to Firebase. Add the Push Notifications and
   Background Modes capabilities in Xcode.
3. Android needs the signing key's SHA-1 and SHA-256 added in Firebase.
4. Build with `--dart-define=APP_MODE=live --dart-define=API_BASE_URL=https://…/api/v1`
   and no `FIREBASE_EMULATOR`.

`API_BASE_URL` never defaults to a production server.

### How live mode differs

- Prices are worked out by the server from the day's metal rates. The merchant
  enters grade, weight and charges, and sees the price before submitting.
- The shop location is set in **Profile → Edit**; listings need it.
- While a shop address is typed (registration and profile), the server asks
  Google Places for suggestions. Picking one fills city, state and PIN code. It
  needs `GOOGLE_PLACES_API_KEY` in `Backend/.env` (a server key with **Places
  API (New)** enabled); without it the address is simply typed. Sample mode shows
  three made-up addresses; try "MG Road".
- Exchange options are hidden.
- Sign-out clears everything held in memory.

## Tests

```bash
flutter analyze
flutter test                              # sample mode
flutter test integration_test/smoke_test.dart -d <device id>
```

Against a local server (see above):

```bash
cd ../Backend
scripts/local/with-server.sh "cd ../Merchant-App && flutter test test/live \
  --dart-define=LIVE_API=http://127.0.0.1:5099/api/v1"
scripts/local/with-server.sh "cd ../Merchant-App && \
  flutter test integration_test/live_test.dart -d <simulator id> \
  --dart-define=APP_MODE=live \
  --dart-define=API_BASE_URL=http://127.0.0.1:5099/api/v1 \
  --dart-define=FIREBASE_EMULATOR=127.0.0.1:9099"
```

## Android release

Google Play needs a bundle signed with MGO's own upload key.

1. Create the key once. Keep the file and its passwords somewhere safe, with a
   copy, and never put them in git.

   ```bash
   keytool -genkeypair -v -keystore ~/mgo-merchant-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```

   If `keytool` is not found, use the one inside Android Studio
   (`/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/keytool`).
2. Create `android/key.properties` (git ignores it):

   ```properties
   storeFile=/full/path/to/mgo-merchant-upload.jks
   storePassword=…
   keyAlias=upload
   keyPassword=…
   ```
3. In the Firebase console add the SHA-1 and SHA-256 of this key, and of the
   app signing key shown in Play Console, then download `google-services.json`
   again. Without them phone sign-in fails on the released app.
4. Raise the build number in `pubspec.yaml` for each upload.
5. Build:

   ```bash
   tool/build_android_release.sh https://your-server/api/v1
   ```

The script writes `build/app/outputs/bundle/release/app-release.aab`. It builds
nothing if the server address is missing or local, the Firebase file is missing,
for another app or for a test project, or there is no upload key. It always
builds in live mode. **Upload only a bundle the script made:** `flutter build`
run by hand still allows sample data and, without `android/key.properties`, the
debug key.

## App stores

Privacy policy and terms are in `assets/legal/`; merchants delete their account
in Settings. See [docs/app-store.md](docs/app-store.md) for what must be done
before submitting.

## Open decisions

These are assumptions to confirm with MGO. Blueprint items marked "proposed"
are not approved business rules.

| Topic | Current assumption |
|---|---|
| Login | Phone and 6-digit OTP |
| Sign-up | The business registers with details and documents; MGO approves or rejects. One approval also verifies KYC |
| Numbers | A mobile number is either a customer's or a merchant's, never both |
| Listing statuses | The backend's: Draft, Pending, Active, Rejected, Paused, Booked, Sold, Hidden. No Expired |
| Drafts | Need only a metal, category and name |
| Re-review | Metal, grade, weight, diamond, hallmark or photo changes; not charges |
| Resume | A paused listing goes straight back to Active |
| Reports | IST, week starts Monday, custom range up to 366 days |
| View, Touch, Contact | The blueprint's proposed definitions; totals, not unique customers |
| Low engagement | 100+ views with touch rate under 12% or contact rate under 1.5% |
| Enquiry statuses | New, Contacted, Follow-up, Interested, Converted, Not interested, Closed |
| Plans | Sold through Apple and Google Play; Razorpay as a choice on Android. See `Backend/docs/store-billing.md` |

## Not built yet

Exports, staff roles, chat, invoice and hallmark
certificate uploads, MGO Privé and immediate-sale options, relisting,
localisation and dark mode.

Push notifications and real SMS are written but untested: they need the real
Firebase project and a real phone.

## Build notes

- `ios/Flutter/*.xcconfig` limit simulator builds to Apple silicon. Xcode 27
  rejects Flutter 3.44's two-architecture framework check. Remove the line after
  upgrading Flutter.
- The iOS deployment target is 15.0, the lowest Xcode 27 accepts.
- Android release builds use the debug key until `android/key.properties`
  exists. See "Android release".
