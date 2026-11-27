# MGO Merchant Hub

Merchant app for My Gold Online: manage jewellery listings, enquiries and a
customer book, and see views, touches and contacts.

**This build runs entirely on sample data.** It makes no calls to the MGO
backend, sends no SMS and stores nothing: restarting the app resets it.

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
| Sign-in | Splash, sign in, access request, OTP, account status |
| Home | Views chart, metric tiles, listing status, shortcuts, top listings, follow-ups |
| Listings | Search, filter, sort, detail, status actions, create and edit, photos |
| Reports | Date presets and custom range, categories, ranking, low engagement, listing analytics |
| Customers | Enquiries with status, notes and follow-ups; customer book |
| Account | Notifications, profile, subscription, settings, support |

## Code layout

```
lib/
  app/       theme, router, tab shell
  core/      models, business rules, formatting, paging
  data/      repository interfaces, sample implementations, providers
  features/  one folder per area
  shared/    widgets and charts
```

To connect the backend, implement the interfaces in
`lib/data/repositories/repositories.dart` and change
`lib/data/providers/repository_providers.dart`. Then set `appMode` in
`lib/core/config/app_mode.dart` to `live`, which hides the sample markers.

Screens that still name a `Mock*` class and need a change then: the phone
number check and resend timer on sign-in and OTP, the sample accounts sheet,
and the sample scenarios list in Settings.

## Tests

```bash
flutter analyze
flutter test
flutter test integration_test -d <device id>
```

## Open decisions

These are assumptions to confirm with MGO. Blueprint items marked "proposed"
are not approved business rules.

| Topic | Current assumption |
|---|---|
| Login | Phone and 6-digit OTP |
| Sign-up | An access request; an admin assigns the merchant role |
| Listing statuses | The backend's: Draft, Pending, Active, Rejected, Paused, Booked, Sold, Hidden. No Expired |
| Drafts | Need only a metal, category and name |
| Re-review | Metal, purity, weight, diamond or hallmark changes; not price |
| Resume | A paused listing goes straight back to Active |
| Reports | IST, week starts Monday, custom range up to 366 days |
| View, Touch, Contact | The blueprint's proposed definitions; totals, not unique customers |
| Low engagement | 100+ views with touch rate under 12% or contact rate under 1.5% |
| Enquiry statuses | New, Contacted, Follow-up, Interested, Converted, Not interested, Closed |
| Plans | Sample names, prices and limits |

## Not built yet

Real sign-in and token storage, backend APIs, push, email and SMS, scheduled
reminders, exports, payments, staff roles, maps and store location, invoice and
hallmark certificate uploads, price breakdown by live metal rate, MGO Privé and
immediate-sale options, store QR, relisting, localisation and dark mode.

## Backend gaps to close

Compared with the current MGO backend:

- Drafts require every field and at least one photo.
- Uploading a new photo replaces all existing photos.
- Listing creation needs latitude and longitude; the app does not collect them
  yet.
- There is no seller "mark sold" or "withdraw" action.
- Resuming a listing depends on the subscription system being enabled.
- There is no server search, performance sort or status count for listings.
- Edits to approved listings can return them to review even for price changes.
- There are no enquiry, customer, follow-up or engagement event tables.
  Contact taps are not recorded anywhere today.
- A user has one push token, so two MGO apps would overwrite each other.
- Prisma migrations cannot build a fresh database.

## Build notes

- `ios/Flutter/*.xcconfig` limit simulator builds to Apple silicon. Xcode 27
  rejects Flutter 3.44's two-architecture framework check. Remove the line after
  upgrading Flutter.
- The iOS deployment target is 15.0, the lowest Xcode 27 accepts.
- Android release signing is still Flutter's debug default.
