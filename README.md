# allin

A native SwiftUI prototype of allin, a social accountability app where friends challenge each other, commit to goals and put a social reward or forfeit on the line. This demo uses gym attendance and photo proof as its example, not exercise, calorie, wearable or nutrition tracking. No money is processed.

## Current status

This repository is a **native UI foundation and isolated demo**, not a complete or production-ready service. The allin identity has a rounded monoline "allin" wordmark with a red dot on the i, a light (warm paper and ink) and dark (black and white) design system that follows the system appearance, one poker-chip red accent with per-friend avatar tints, and a monthly-first four-week sample round. Onboarding starts from the invite: welcome, then join with a code (`MADRID24`) or set up a challenge in four steps, then "I'm in", then Continue with Apple or Google, then a name and an optional profile photo (chosen from the library, resized and kept only on this iPhone; it can be changed from You). After creating a challenge, an invite step shows what friends will see (who invited them, the rules, the stake and a code) and who is in so far; Round has an invite button for existing challenges. A challenge that hasn't started yet (sample: Morning Crew, starts tomorrow) shows the starting line in Round: when day one is, everyone at 0%, who's in with open seats, an invite button and the locked rules; Today lists it as starting soon, and visits only count once it starts. In a running round where nobody has checked in yet, nobody is marked in danger. Codes are local placeholders and sharing says invites are not available yet. Sign-in is asked only at that moment of commitment; until accounts exist it says so and offers to keep exploring locally. It has three tabs (Today, Round, You) with the Check in button in the tab bar's Liquid Glass accessory on iOS 26+ (floating material button on iOS 18–25), sample Madrid Grind and Early Birds data, accessibility labels, and deterministic rule tests. Today shows the person's single week of visits (a visit counts in every challenge they are in), the most urgent challenge, each challenge's weekly progress and which friends went today. Round switches between challenges and shows the round as a race towards 100%, with the last place marked in danger, plus a week-by-week table and a link to Rules & history: the stake, the deal everyone accepted (locked mid-round), the crew's combined visits week by week, and past rounds with who won, who paid and the verdict. Check in is camera only: one photo taken on the spot, with the rear camera or a selfie, switched like the iPhone camera (library photos never count). The review shows the photo with a day-and-time stamp, plus an optional caption. Photos stay in memory only; the final button explains that checking in is not available yet and offers a clearly labelled preview of what happens next, and **no visit is recorded**. On the simulator, which has no camera, the shutter uses a plain sample photo. Proof that a stake was paid can come from the library, on the verdict screen. When a round ends, Round shows a banner that opens the verdict (also reachable from Rules & history > History): the winner revealed with a short animation and success haptic (reduced motion respected), the final table with who pays up, the stake with a button to post proof, a 9:16 story card to share, and a rematch with stake ideas or your own. Proof, sharing and the rematch say they are not available yet. Sample data is not labelled on screen, but no action pretends to succeed: check-in and nudges say they are not available yet. The name entered during onboarding is saved locally under `gym_swift_demo_name` to preserve existing previews; no Supabase profile is created. Buttons for check-ins and nudges explain that nothing was uploaded or sent. No photo, message, invite, or payment is published. Apple/Google sign-in, account deletion, actual challenge CRUD, RLS-aware photo storage and check-ins, and notifications are **not implemented**. Do not treat the sample leaderboard or monthly champions as real results.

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

`GymSwift.xcodeproj` is generated **and tracked** so the repository opens in Xcode on a machine without XcodeGen. Regenerate it with `xcodegen generate` after adding Swift files or changing `project.yml`. The on-device display name is `allin`; the project/scheme, source folder, existing local demo key and bundle identifier `com.danielfernandezrajal.gymswift` remain unchanged to preserve the prototype's installation and stored name. The bundle identifier is deliberately different from the Expo app so both can be installed on one phone. Change it to one you own and select your Apple Team in Signing & Capabilities before installing on an iPhone. Simulator builds do not need developer signing. The camera usage description is declared for check-in photos; no notification permission is requested yet.

## Design and code structure

- `GymSwift/App`: app entry and exactly three native tabs: Today, Round, You. Check in is a tab bar accessory, available from every tab.
- `GymSwift/Assets.xcassets`: allin app icon (1024px, cream wordmark and red dot on ink), generated from `Branding/make_logo.py`. The in-app wordmark is drawn in SwiftUI (`BrandWordmark`) with the same geometry so it adapts to light and dark mode.
- `GymSwift/Design`: adaptive light/dark allin palette, typography, reusable cards/actions, accessible progress indicators and conditional system glass.
- `GymSwift/Features/Onboarding`: three short steps: value proposition, local name, create/join preview choices. Reduced motion is respected.
- `GymSwift/Features/Challenge`: demo four-step rules review and invite-code preview. Neither creates a challenge nor records rule acceptance.
- `GymSwift/Features/Home`, `Challenge`, `Profile`: clearly marked demo states, including local photo selection, multiple sample challenge details and a monthly rematch concept separate from the eight-week sample; no fake network writes.
- `GymSwift/Models`: sample fixtures and pure calendar/progress calculations. These are UI aids, not competition-authoritative server logic.
- `GymSwiftTests` and `GymSwiftUITests`: pure-rule tests plus create- and join-path demo-onboarding UI tests. The UI test's launch argument resets **only** the local preview name before the test.

## Backend and release roadmap

GymDev is a separate Supabase **test** project. This native app deliberately has no URL, publishable key, access token or service-role key committed. Its existing schema is still legacy and lacks private check-in storage, immutable accepted rules and result RPCs. Do not point the native app at that schema and call it ready. Next stages: create RLS-audited common migrations and server-side competition calculations; add provider-authenticated native Swift session handling and profile storage; implement challenge invitation/acceptance and camera-to-private-storage check-ins; wire Home/feed/reactions/nudges, leaderboard/jokers/streaks, recap/trophies and useful notification preferences; test with two separate users and a nonmember; then perform signed-device QA, accessibility pass, final artwork, privacy disclosures and TestFlight validation. A passing Xcode build proves only the native shell builds, not that OAuth, push or secure photo access works.

Do not put service-role keys or personal tokens in an iOS `.xcconfig`, source file, asset, or shared screenshot. Once backend APIs exist, use a local ignored settings file for the public project URL/publishable key and keep privileged operations on the server. No money is processed in Gym.
