# BookMyPooja Android 1.0.2 (versionCode 6)

**Release name:** `1.0.2 (6) – Notifications & Lead Capture`
**Date:** 27 Nov 2026
**Package:** `com.bookmypooja.bmp_app`
**Files:**
- `BookMyPooja-1.0.2-6.aab`: upload to Play Console
- `BookMyPooja-1.0.2-6.apk`: for direct install / QA

Both are signed with the Play upload key (SHA-256 `43:C3:64:A5:…:62:31:59`).

---

## Play Store "What's new" (en-IN, under 500 characters)

```
What's new in BookMyPooja:
• Notifications: get booking updates and puja reminders right on your phone. Tap one to open the right page in the app.
• New notification bell: see your recent notifications in one place, with unread ones highlighted.
• Fixed: "Log out" was hidden behind the navigation bar on some Android phones.
• General performance and stability improvements.
```

---

## Internal release notes

### New
- **Push notifications (BMP-16):** FCM device token is generated on Android and iOS and saved to the
  user as `androidDeviceToken`. The token is unregistered on logout.
  - Notifications show as heads-up alerts through the high-importance `bmp_updates` channel, with a
    branded status-bar icon and colour.
  - Tapping a notification (from the tray, or the in-app banner when the app is open) deep-links to
    its route.
  - The in-app banner was redesigned: the whole banner is tappable and it can be swiped away.
- **Notification bell** in the header (signed-in users only): unread badge, plus a sheet listing the
  last 10 notifications received on the device. The list is stored in the app cache.
- **TeleCRM lead capture on sign-up/login** (`POST /pooja-leads/crm/generic`, `source: BMP-Android`):
  - *New user:* sent after they complete their profile (name, gender, DOB) with
    `pooja-enquired: "Signed up After Logged in with Android"`.
  - *Existing user:* sent right after OTP verification, using details from the `/auth` response, with
    `pooja-enquired: "Logged in with Android"`.
  - The call runs in the background, so a CRM failure never blocks sign-in.

### Fixed
- **Log out not reachable:** the account sheet (and option-picker sheets) now leave room for the
  Android navigation bar on edge-to-edge devices (Android 15+ with 3-button navigation).

### QA checklist
- [ ] Fresh install → sign up with a new number → complete profile → lead appears in TeleCRM as "Signed up After Logged in with Android".
- [ ] Log out → log in with an existing number → lead appears as "Logged in with Android".
- [ ] Account sheet: "Log out" fully visible and tappable with 3-button and gesture navigation.
- [ ] Send a test push with the app killed, in the background, and in the foreground; tap opens the right page; the bell badge updates.
