# GymSwift project instructions

GymSwift is a separate native SwiftUI app. Do not edit the adjacent Expo Gym or Vita repositories for native UI work. Keep the product about attendance, photo proof, friends, and social stakes; never add exercise, calories, nutrition, HealthKit, or coaching.

Run `xcodegen generate` after adding Swift files or changing `project.yml`; the generated Xcode project is tracked. Verify with `xcodebuild -project GymSwift.xcodeproj -scheme GymSwift -destination 'platform=iOS Simulator,name=iPhone 17 Pro' CODE_SIGNING_ALLOWED=NO build` and the same command ending with `test`. iOS 18+ is supported; use native `glassEffect` only when iOS 26 is available and material fallback otherwise.

Accounts, creating, inviting, joining, check-ins, profile photos, chat, reactions, results and rematches are real (`GymSwift/Backend`, `Account`). Notifications and nudges are built but not delivered until the APNs key is set on the server; stake proof photos and sharing a result are demo-only. Do not imply one of those is real until its Supabase backend/RLS path exists and is tested. `Account` decides the mode: with `Config/Supabase.xcconfig.local` the app is live, without it (or with `-reset-demo-for-ui-tests`) it shows example data, and `-fake-backend` runs the live flow against memory in Debug builds (add `-fake-running` to start inside a running challenge, or `-fake-finished` for one that just ended). Never put private tokens or service-role keys in the iOS bundle.

`MEMORIA.md` is the project's shared memory: current state, decisions and next step. Read it before starting, and update it when finished work changes any of them.
