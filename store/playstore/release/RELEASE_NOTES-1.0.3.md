# BookMyPooja Android 1.0.3 (versionCode 7)

**Release name:** `1.0.3 (7) – Payments Hotfix`
**Date:** 30 Nov 2026
**Package:** `com.bookmypooja.bmp_app`
**Type:** Hotfix for 1.0.2 (6). Roll out to 100% as soon as it's approved.
**Files:**
- `BookMyPooja-1.0.3-7.aab`: upload to Play Console
- `BookMyPooja-1.0.3-7.apk`: for direct install / QA

Both are signed with the Play upload key (SHA-256 `43:C3:64:A5:…:62:31:59`, same as 1.0.2).
Built with `flutter build appbundle --release --dart-define-from-file=env/prod.json`. `RAZORPAY_KEY`,
`GOOGLE_API_KEY` and `SANITY_PROJECT_ID` were confirmed present in `libapp.so` of both files.

---

## Play Store "What's new" (en-IN, under 500 characters)

```
What's new in BookMyPooja:
• Fixed: tapping "Place Order" now opens the payment page again.
• Clearer progress while your order is created, payment opens and your booking is confirmed.
• Payments recover better from slow or dropped internet, and payment messages now show inside the checkout.
• Fixed: address search and downloadable puja guides.
• General performance and stability improvements.
```

---

## Root cause (1.0.2 incident)

1.0.2 (6) was built with `flutter build appbundle --release` **without**
`--dart-define-from-file=env/prod.json`. The build-time values `RAZORPAY_KEY`, `GOOGLE_API_KEY` and
`SANITY_PROJECT_ID` compiled to empty strings:

- **Payments:** with no Razorpay key, `displayRazorpay` refused to open checkout. The error toast was
  drawn behind the inline checkout bottom sheet, so tapping "Place Order" seemed to do nothing.
  Each tap still created an unpaid order on the backend (`POST /orders`).
- **Google Places** (address search) and **Sanity** (downloadable pooja guides) were also unconfigured.

`API_HOST` and `SITE_URL` were unaffected because their in-code defaults match production.
1.0.0 (1) and (2) were built correctly.

---

## Internal release notes

### Fixed
- **Razorpay checkout not opening** (all payment screens): the release is built with the production
  env file again.
- **Hidden payment errors in the inline checkout:** errors are now shown inside the sheet, above
  Place Order, instead of as a toast behind it.
- **Paise dropped in cart checkout:** the amount sent to Razorpay was `amount.toInt() * 100`
  (₹1180.50 → ₹1180). It is now rounded to the nearest paisa.
- **Address search and pooja guides:** fixed by the same env-file fix.

### Improved: payment reliability (Android)
- **One shared payment flow** (`lib/core/utils/payment_flow.dart`): create order → Razorpay →
  verify. Inline checkout, cart checkout and both "pay remaining balance" screens now use it.
- **20-second timeouts** on creating the order, on checkout appearing, and on verifying the payment,
  so the flow can never hang. There is no limit while the user is in checkout or a UPI app.
- **Lost results are recovered:** if the app is back in front and no result arrives (e.g. Android
  recreated the app while a UPI app was open), the app asks the Razorpay plugin for the stored
  result (`resync`) before giving up.
- **Verification is safe after money is taken:** a network failure during verification is retried
  once. If it still fails, the user sees "Payment received. We're confirming your booking…",
  not "Payment failed".
- **Clear messages** for no internet, a slow server, a failed order and a failed payment. Closing
  checkout shows nothing, as on the website.
- **Progress overlay:** "Creating your order…" → "Opening secure payment…" → "Confirming your
  payment…". It blocks back, swipe-to-close and double taps while a payment is running.

### Build safety
- `android/app/build.gradle.kts` now **fails any release build** that is missing `RAZORPAY_KEY`,
  `GOOGLE_API_KEY` or `SANITY_PROJECT_ID`, and prints the correct command.
- Known warning: `flutter build appbundle` reports "failed to strip debug symbols" because the
  Android SDK `cmdline-tools` component is not installed, so Flutter can't run its check. The
  native libraries in the bundle are stripped and the debug symbols are packaged in
  `BUNDLE-METADATA`. Install `cmdline-tools` from Android Studio's SDK Manager to clear it.

### Includes
Everything in 1.0.2 (6): push notifications, notification bell, TeleCRM lead capture and the
log-out fix.

### Tested before release (debug build with prod env, Samsung SM A566E, Android 17)
- [x] Inline checkout → Place Order: loader shows, Razorpay opens with the right amount.
- [x] Checkout left open for 25–30 s: no false timeout.
- [x] Exit checkout: no error, loader clears, Place Order works again.
- [x] Release build without the env file fails; with it, all keys are in the bundle and APK.

### QA checklist (on the release APK / internal testing track)
- [ ] Fresh install of `BookMyPooja-1.0.3-7.apk` → Book Now → Place Order: loader, then Razorpay opens.
- [ ] Complete a real payment (lowest-priced package) → "Booking confirmed!" → booking success screen → order in My Orders.
- [ ] Close checkout without paying → no error, Place Order usable again.
- [ ] Airplane mode on → Place Order → "No internet connection…" shown inside the sheet within 20 s.
- [ ] Pay with a UPI app → switch back to BookMyPooja → result is picked up (success or failure), never stuck on the loader.
- [ ] Cart checkout page and "Pay remaining" (My Orders and order detail): loader shows and payment completes.
- [ ] Address search (Google Places) returns suggestions.
- [ ] A downloadable pooja guide opens.
- [ ] Check Razorpay dashboard: UPI was not offered in checkout during testing (only Cards, Netbanking, Wallet). Confirm whether UPI is enabled for the live account.

### Housekeeping
- Unpaid "Demo" ₹10 orders were created on production while testing on 30 Nov, plus any made by
  "Place Order" taps on 1.0.2. They can be cleaned up.
