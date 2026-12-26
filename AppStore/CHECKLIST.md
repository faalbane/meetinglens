# Putting MeetingLens in the Mac App Store

Everything here is ready except what only the account holder can do. Allow about half an hour, plus Apple's review.

## Before you start

- [ ] The Apple Developer membership of NextUp Technologies LLC (team KG995F45CM) is active.
- [ ] In App Store Connect, under Business, the **Paid Apps Agreement** is in effect, with the bank account and the tax
      form. Until then the purchase does not even load in Apple's test environment.
- [ ] The company has joined the [Small Business Program](https://developer.apple.com/app-store/small-business-program/),
      so Apple keeps 15% and not 30%.
- [ ] Xcode > Settings > Accounts shows that team.
- [ ] The newest run of **App Store version** on this repository's Actions page is green. It builds this project on
      macOS 26 and 27, starts it in the sandbox, and buys Pro in Apple's test store.
- [ ] A screen recording from a real Mac with **macOS 27**: the first launch with both questions, a short recording,
      notes, and a purchase with a sandbox account. Apple often asks for this, so send it along.

## Submit

1. App Store Connect > Apps > + > New App. Platform macOS, name **MeetingLens: AI Meeting Notes**, language English
   (U.S.), bundle ID `co.nextuptechnologies.meetinglens.appstore` (register it when asked), SKU `meetinglens-mac`.
2. In the new app: In-App Purchases > + > Non-Consumable. Take every field from the table in `LISTING.md`. The product ID
   has to match exactly, and it can never be used again if you delete it. Leave Family Sharing off, because it cannot be
   turned off again.
3. Open `AppStore/MeetingLens.xcodeproj`, choose the MeetingLens scheme, then Product > Archive.
4. In the Organizer: Distribute App > App Store Connect > Upload.
5. Paste the texts from `LISTING.md` and add the pictures from `screenshots`. `meetinglens-purchase-store.png` is only for
   the review of the purchase, because it shows a price.
6. App Privacy: **Data Not Collected**. Privacy policy: https://nextuptechnologies.co/app-privacy#meetinglens
7. Age rating: answer None or No everywhere. Price of the app: Free. Encryption is already answered in Info.plist.
8. Pricing and Availability: leave out China mainland, where AI apps need a license. For the European Union, Apple asks
   whether you are a trader. A company is one, and its address, phone number and email are shown there.
9. On the version page, under In-App Purchases, **select MeetingLens Pro**. The first purchase is only reviewed together
   with a version of the app.
10. Paste the review notes, attach the screen recording, choose the build, and press Submit for Review.

## What this version does differently

The project compiles the same source with `APPSTORE`. That
- runs the app in the App Sandbox with these rights: the microphone and the sound of the Mac, folders the person chooses,
  and outgoing connections for a person's own AI service;
- sells Pro as an in-app purchase (`Sources/MeetingLens/Purchase`). License keys, the shop on the website, the tip jar,
  "Check for Updates" and "More apps by NextUp Technologies" are not part of it (guidelines 2.4.5 and 3.1.1);
- has its own bundle ID, so it can sit next to the downloaded version. Each has its own meetings, settings and Pro.

## Try the purchase yourself

App Store Connect > Users and Access > Sandbox > Test Accounts: add one. Run the app from Xcode, press Buy, and sign in
with that account when macOS asks. No money moves.

## Already checked

- Every push builds the project, starts it in the sandbox on macOS 26 and 27, and runs all tests inside it: buying,
  restoring, a refund, a purchase that waits for approval, the keychain, the Trash and a folder the person chose.
- The first launch has one button, Continue, before macOS asks its two questions (guideline 5.1.1).
- No text goes to an AI service on the internet before the person allows it for that service by name (guideline 5.1.2).
- The pictures and texts show no price (guideline 2.3.7), except the picture for the purchase review.
- The icon has every size up to 1024 pixels.

## Watch for in review

- **"Tell us more about your app" (2.1)** is the usual first answer. Reply with the screen recording and the review notes.
- **Recording (2.5.14).** The person agrees to tell the others before the first recording, the window and the menu bar
  show that it runs, and macOS shows its own sign.
- **The name.** Only creating the app in App Store Connect proves that it is free. If it is taken, try
  "MeetingLens Meeting Notes".
