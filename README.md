# allin

A native SwiftUI prototype of allin, a social accountability app where friends challenge each other, commit to goals and put a social reward or forfeit on the line. This demo uses gym attendance and photo proof as its example, not exercise, calorie, wearable or nutrition tracking. No money is processed.

## Current status

This repository is a **native UI foundation and isolated demo**, not a complete or production-ready service. The allin identity has a rounded monoline "allin" wordmark (green dot on the i), a dark/green design system and a monthly-first four-week sample round. It has a three-step onboarding, four-step challenge-creation preview, sample invite-code/rules preview (`MADRID24`), three-tab SwiftUI shell, Liquid Glass on iOS 26+ (material fallback on iOS 18–25), sample Madrid Grind progress/feed/leaderboard, accessibility labels, and deterministic rule tests. Challenge first lists two sample crews, then opens the selected crew's details. Home's `+ Check in` preview lets you pick a sample challenge and select a photo from the library; the image is shown in memory only while the preview is open, and **no visit is recorded**. Challenge > History opens an illustrative month-end concept: sample final, champion history, attendance, countdown and a local next-round stake preview. Demo data is explicitly marked as sample. The name entered during onboarding is saved locally under `gym_swift_demo_name` to preserve existing previews; no Supabase profile is created. Buttons for check-ins and nudges explain that nothing was uploaded or sent. No photo, message, invite, or payment is published. Real photography, Apple/Google sign-in, account deletion, actual challenge CRUD, RLS-aware storage/check-ins, camera capture and notifications are **not implemented**. Do not treat the sample leaderboard or monthly champions as real results.

The older Expo/React Native application remains separate at `../Gym` when both repositories are checked out side-by-side; this project does not import Vita or copy its UI or assets. The product contract is in that repository's `PRODUCT_RULES.md`. Server calculations and RLS must be shared between both apps rather than implemented independently on clients.

## Build and run

Requires macOS, Xcode 26+ and XcodeGen. Minimum deployment target: iOS 18. Liquid Glass is enabled at runtime on iOS 26+, with `.ultraThinMaterial` fallback for earlier versions.

```sh
cd GymSwift
xcodegen generate
open GymSwift.xcodeproj
```

In Xcode select the **GymSwift** scheme and an iPhone simulator, then Build/Run. Simulator command-line verification:

```sh
xcodebuild -project GymSwift.xcodeproj -scheme GymSwift -destination 'platform=iOS Simulator,name=iPhone 17 Pro' CODE_SIGNING_ALLOWED=NO build
xcodebuild -project GymSwift.xcodeproj -scheme GymSwift -destination 'platform=iOS Simulator,name=iPhone 17 Pro' CODE_SIGNING_ALLOWED=NO test
```

`GymSwift.xcodeproj` is generated **and tracked** so the repository opens in Xcode on a machine without XcodeGen. Regenerate it with `xcodegen generate` after adding Swift files or changing `project.yml`. The on-device display name is `allin`; the project/scheme, source folder, existing local demo key and bundle identifier `com.danielfernandezrajal.gymswift` remain unchanged to preserve the prototype's installation and stored name. The bundle identifier is deliberately different from the Expo app so both can be installed on one phone. Change it to one you own and select your Apple Team in Signing & Capabilities before installing on an iPhone. Simulator builds do not need developer signing. No camera or notification permission has been declared because those features are not installed yet.

## Design and code structure

- `GymSwift/App`: app entry and exactly three native tabs: Home, Challenge, You. Check-in is an action from Home.
- `GymSwift/Assets.xcassets`: allin app icon (1024px, wordmark on dark) and the transparent in-app wordmark `BrandMark`. Both are generated from `Branding/make_logo.py`; source SVGs live in `Branding/`.
- `GymSwift/Design`: dark allin palette, typography, reusable cards/actions, accessible progress indicators and conditional system glass.
- `GymSwift/Features/Onboarding`: three short steps: value proposition, local name, create/join preview choices. Reduced motion is respected.
- `GymSwift/Features/Challenge`: demo four-step rules review and invite-code preview. Neither creates a challenge nor records rule acceptance.
- `GymSwift/Features/Home`, `Challenge`, `Profile`: clearly marked demo states, including local photo selection, multiple sample challenge details and a monthly rematch concept separate from the eight-week sample; no fake network writes.
- `GymSwift/Models`: sample fixtures and pure calendar/progress calculations. These are UI aids, not competition-authoritative server logic.
- `GymSwiftTests` and `GymSwiftUITests`: pure-rule tests plus create- and join-path demo-onboarding UI tests. The UI test's launch argument resets **only** the local preview name before the test.

## Backend and release roadmap

GymDev is a separate Supabase **test** project. This native app deliberately has no URL, publishable key, access token or service-role key committed. Its existing schema is still legacy and lacks private check-in storage, immutable accepted rules and result RPCs. Do not point the native app at that schema and call it ready. Next stages: create RLS-audited common migrations and server-side competition calculations; add provider-authenticated native Swift session handling and profile storage; implement challenge invitation/acceptance and camera-to-private-storage check-ins; wire Home/feed/reactions/nudges, leaderboard/jokers/streaks, recap/trophies and useful notification preferences; test with two separate users and a nonmember; then perform signed-device QA, accessibility pass, final artwork, privacy disclosures and TestFlight validation. A passing Xcode build proves only the native shell builds, not that OAuth, push or secure photo access works.

Do not put service-role keys or personal tokens in an iOS `.xcconfig`, source file, asset, or shared screenshot. Once backend APIs exist, use a local ignored settings file for the public project URL/publishable key and keep privileged operations on the server. No money is processed in Gym.
