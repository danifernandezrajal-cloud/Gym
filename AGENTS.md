# GymSwift project instructions

GymSwift is a separate native SwiftUI app. Do not edit the adjacent Expo Gym or Vita repositories for native UI work. Keep the product about attendance, photo proof, friends, and social stakes; never add exercise, calories, nutrition, HealthKit, or coaching.

Run `xcodegen generate` after adding Swift files or changing `project.yml`; the generated Xcode project is tracked. Verify with `xcodebuild -project GymSwift.xcodeproj -scheme GymSwift -destination 'platform=iOS Simulator,name=iPhone 17 Pro' CODE_SIGNING_ALLOWED=NO build` and the same command ending with `test`. iOS 18+ is supported; use native `glassEffect` only when iOS 26 is available and material fallback otherwise.

The current UI is explicitly demo-only. Do not imply a check-in, invite, notification, or result is real until the shared Supabase backend/RLS path exists and is tested. Never put private tokens or service-role keys in the iOS bundle.

## Screenshots from cloud sessions

Cloud (Linux) sessions cannot run Xcode or the simulator. To show the user real screenshots, push to a `claude/**` branch: `.github/workflows/screenshots.yml` runs on a macOS runner, runs the full test suite plus `GymSwiftUITests/ScreenshotTourUITests` (only active when `SCREENSHOT_DIR` is set), and commits the PNGs to `screenshots/` on the same branch. Watch the run with `gh api repos/danifernandezrajal-cloud/gym/actions/runs`, then `git pull` and send the images from `screenshots/` to the user. When new screens are added, extend the tour test.
