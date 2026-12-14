# App Store submission: MGO Merchant

Checked against the App Review Guidelines as known on 30 November 2026. Read the
current guidelines before submitting. Apple decides; nothing here guarantees
approval.

## Done in the app

| Guideline | What was done |
|---|---|
| 5.1.1(i) Privacy policy | Privacy policy and terms readable before sign-in, on the account status screen, in Profile and in Settings |
| 5.1.1(ii) Consent | Registration needs a ticked acceptance box; sign-in states the agreement |
| 5.1.1(v) Account deletion | Settings → Delete account; "Delete my registration" before approval. Server erases the data |
| 3.1.1 In-app purchase | iPhone sells plans only through Apple. No other payment method is shown or built into the iPhone app |
| 3.1.1 Paid banners | Sold as consumable in-app purchases, only after MGO approves the banner. The section is hidden while banner sales are off |
| 3.1.2 Subscriptions | Price and period on each button, renewal terms, Restore purchases, manage or cancel, links to privacy and terms |
| 1.2 User content | Terms forbid abusive content; enquiries have "Report this enquiry" and "Block this customer"; blocked people are listed in Settings and MGO is told; MGO reviews listings |
| 1.5 Support | Help is reachable without signing in and shows MGO's phone and email |
| Privacy manifest | `ios/Runner/PrivacyInfo.xcprivacy`, no tracking |
| Export compliance | `ITSAppUsesNonExemptEncryption` is false (HTTPS and keychain only) |
| Devices | iPhone only, portrait. Apple may still test it on an iPad |

## Still to do before submitting

Each of these causes a rejection or a broken build if skipped.

1. **Migrate and deploy** the backend (account deletion and blocking are new; see
   `Backend/docs/merchant-hub-release.md`) and the customer website, then
   check these open: `/merchant/privacy.html`, `/merchant/terms.html`,
   `/merchant/delete-account.html`.
2. **Support contact:** in the admin panel's site settings, enter the support
   phone and email. Without them Help shows no way to reach MGO.
3. **Firebase for iOS:** the Apple identifier is `com.mygoldonline.merchant`.
   `GoogleService-Info.plist` is on the Runner target and its URL scheme is in
   `Info.plist`. Still upload an APNs key and add the Push Notifications capability.
4. **Demo account for App Review (2.1).** Reviewers cannot receive your SMS or
   wait for approval. In the Firebase console add a test phone number with a fixed
   code. Register it on the live server, approve it, give it a few listings and
   enquiries. Put the number and code in App Review notes, and say that MGO
   approves merchants after checking documents. Do not let the reviewer's deletion
   test be a surprise: recreate the account if it is deleted.
5. **Legal review** of `assets/legal/`. They are drafts written from what the code
   does. Confirm the company's legal name and address, the grievance officer
   required in India, retention periods, and the rule that identity documents are
   kept when an account has transactions. After edits run
   `python3 tool/build_legal_pages.py`.
6. **Real iPhone test:** SMS sign-in, push, camera, photos, location, deletion.
7. **Plans:** set up the products and server settings in
   `Backend/docs/store-billing.md`, and test a purchase, renewal, restore and
   cancellation in Apple's sandbox. If plans are switched on but Apple has no
   products, the screen says they are not available and Apple will reject it.
8. **Banners:** if sales are on at review time, create the six consumable
   products, add a review screenshot to each, submit them with the version, and
   give the demo account one approved, unpaid banner.
9. **Build** with `tool/build_ios_release.sh https://…/api/v1`.

## App Store Connect

- Privacy policy URL: the deployed `/merchant/privacy.html`. Add a support URL.
- Category: Business. Say in the description that it is for MGO merchants.
- Age rating: answer the questionnaire truthfully.
- Screenshots: iPhone, from a **live** build (sample builds show a "Sample data"
  badge).
- App Privacy answers, all "linked to you", purpose "App Functionality", no
  tracking: name, email address, phone number, physical address, precise
  location, photos, customer support, other user content, contacts (the customer
  book), device ID, purchase history, sensitive info and other data (identity and
  business documents).

## Risks to decide on

- **Acting on blocks and reports.** Apple expects MGO to act on them quickly,
  usually within 24 hours. Decide who watches the admin notifications.
- **App icon** carries a small four-pointed mark at the bottom right that looks
  like an image generator's watermark. Replace it with clean artwork you own.

## Google Play

Plans use Play Billing, with Razorpay as a choice only after enrolment in user
choice billing (see `Backend/docs/store-billing.md`). Also needs the same deployed privacy URL and `/merchant/delete-account.html`, the Data
safety form, and MGO's upload key (none is set up yet). Build with
`tool/build_android_release.sh https://…/api/v1`; see "Android release" in the
README.
