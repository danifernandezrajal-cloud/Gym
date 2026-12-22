# Backend

Supabase project **GymShift** (`ualbbveupbppxlgviggy`, eu-west-1). It shares nothing with the older Expo app's project.

## Phases

1. **Accounts and challenges**: database done and the app uses it, through `GymSwift/Backend`.
2. **Check-ins**: private photo, server time, one visit counts in every challenge. Done and used by the app.
3. **Crew**: chat, reactions, nudges, reporting and blocking. Done and used by the app.
4. **Results**: ranking, winner, who pays, rematch, all computed on the server. Done and used by the app.
5. **Notifications**: built; nothing is sent until the Apple key is added (see below). Account deletion works; still missing: revoking the Apple token.

## Rules in phase 1

- Rules are fixed from creation. To change them, cancel and create another challenge.
- Its creator picks the day it starts, from today up to 60 days ahead (without one, the next Monday). It begins at 00:00 that day in the creator's timezone, and weeks run 7 days from there.
- It never starts alone: if the day comes with only its creator, it stays `upcoming` and starts the day a friend joins. 30 days past its day with nobody else, it is `not_started` and can't be joined.
- Once a friend is in, the creator can start it today with `start_challenge_now`.
- 2 to 8 people.
- The stake has two optional parts, what the winner gets (`winner_stake`) and what last place owes (`loser_stake`), and needs at least one. `stake` is the whole sentence, written by the server from them; challenges from before only have the sentence.
- A weekly goal of 3 to 6 visits, or none (`weekly_target` null): then whoever goes most wins.
- Joining is accepting the rules. Nobody joins, leaves or cancels after the start.
- Seeing an invite requires being signed in; 20 code lookups per person every 15 minutes.
- Only members can read a challenge, its crew, and their names and photos.
- A challenge can have a crew photo. Only its creator sets, changes or removes it, until it is cancelled; only its crew sees it.

## Rules in phase 2

- A check-in needs its photo uploaded first, to `check-ins/<user id>/<check-in id>.jpg`. The app picks the id, so retrying counts once.
- The server sets the time. It counts once per local day in each running challenge, in that challenge's timezone.
- Check-ins can't be edited, backdated or given another photo. Only people sharing a challenge where it counts can see them.
- Deleting an account deletes its photos and check-ins; friends keep the visit count. The app deletes the photos first, through the Storage API.

## Rules in phases 3 to 5

- Messages and reactions are only for the crew of that challenge. Nobody edits them or deletes other people's.
- Results exist once a round is over. Each week counts at most its target; without one, every visit counts. Most visits wins, fewest pays, ties share the place, and if everyone ties nobody does. Deleted accounts can't win or pay.
- A rematch keeps the name, target, length and timezone, with a new stake (`p_winner_stake`, `p_loser_stake`), and only one can be waiting or running.
  It starts today (not next Monday), so it begins the day the first friend joins. Friends join with its code.
- Notifications are grouped by person, challenge and kind; the chat at most every 10 minutes. Quiet hours hold them back, up to 18 hours. A nudge is once a day per friend and challenge. A nudge carries one of 20 ready-made lines, by key (see `private.nudge_line`; the app's `NudgeLine` must match), and reaches only that friend, as a notification: it is not posted in the chat.
- Reports (a message, a photo or a person, with a reason) go to `private.reports` for review and hide that message or photo from whoever reported it. To review them: `select * from private.reports where reviewed_at is null order by created_at`; delete the message or check-in if needed and set `reviewed_at`. Apple expects a look within 24 hours.
- Blocking (`blocks`) hides that person's messages and photos from whoever blocked them and stops every notification from them, nudges included. Their visits still count. Only people who share a challenge can be blocked, and nobody can see who blocked them.

## Notifications

Triggers and `private.queue_reminders()` fill `private.outbox`. Every minute `pg_cron` runs `private.dispatch_notifications()`, which calls the `send-notifications` Edge Function if something is waiting. The function shows a secret that only the database knows, claims what is due and sends it to Apple. It needs three secrets, set in the dashboard under Edge Functions > Secrets and never in this repository: `APNS_PRIVATE_KEY` (the contents of the `.p8` file), `APNS_KEY_ID` and `APNS_TEAM_ID`. Until then it claims nothing.

Deleting an account made with Sign in with Apple first revokes allin's access to that Apple ID, as Apple requires. The app asks Apple again for a short-lived authorization code and sends it to the `revoke-apple` Edge Function (JWT required), which checks the code belongs to the signed-in person's Apple ID, exchanges it for a token and revokes it. It needs a second key, with Sign in with Apple enabled for the app: `APPLE_SIGNIN_KEY` (the `.p8` contents) and `APPLE_SIGNIN_KEY_ID`, with the team from `APNS_TEAM_ID`. Without them it answers `not_configured` and the account is deleted anyway. `{"check": true}` tells whether Apple accepts the key, using no one's data.

## API for signed-in people

| Call | Result |
|---|---|
| `rpc/create_challenge` | The new challenge, with its code |
| `rpc/preview_invite` | The rules, or no rows if the code doesn't exist |
| `rpc/join_challenge` | The challenge id, or null if the code doesn't exist |
| `rpc/leave_challenge`, `rpc/cancel_challenge` | Nothing; cancelling is for the creator |
| `rpc/start_challenge_now` | Nothing; the creator starts it today once a friend is in |
| `challenges?select=*,challenge_status,challenge_members(*,profiles(*))` | My challenges |
| `rpc/check_in` | Nothing; counts today's visit in every running challenge |
| `check_ins`, `challenge_visits` | Read; yours and the ones in your challenges |
| `check-ins` bucket | Your photos go in `<your user id>/` (3 MB, JPEG); no replacing |
| `challenge_messages` | Read, write with your own `id`, delete yours |
| `check_in_reactions` | Read, add, take back yours; 💪 🔥 👏 😂 🤨, one per person and photo (a new one replaces it) |
| `rpc/create_rematch` | The new challenge's id |
| `challenges?select=challenge_results,rematch_code` | The final table, best first, and the rematch's code; null when there is none |
| `rpc/nudge` (`p_challenge_id`, `p_user_id`, `p_line`) | Nothing; queues a notification for that friend only |
| `rpc/report` (`p_kind`: message, photo or person; `p_target`; `p_reason`: abusive, sexual, spam or other) | Nothing |
| `blocks` (select, insert `blocked_id`, delete) | Who this person blocked |
| `rpc/register_push_token`, `rpc/remove_push_token`, `rpc/save_notification_settings` | Nothing |
| `rpc/delete_account` | Nothing; deletes the signed-in person |
| `profiles` | Read; update your own `display_name` and `avatar_path` |
| `avatars` bucket | Your photo goes in `<your user id>/` (2 MB; JPEG, PNG or HEIC) |
| `challenge-photos` bucket | The crew photo goes in `<challenge id>/` (2 MB, JPEG); only its creator adds or deletes |
| `rpc/set_challenge_photo` | Nothing; points the challenge at an uploaded photo, or at none with null |

Errors to handle: `not_signed_in`, `invalid_timezone`, `too_many_attempts`, `challenge_cancelled`,
`challenge_already_started`, `challenge_full`, `challenge_not_found`, `creator_must_cancel`,
`photo_missing`, `no_active_challenge`, `already_checked_in_today`,
`challenge_not_finished`, `rematch_exists`, `already_nudged_today`, `invalid_nudge`, `invalid_report`, `not_found`, `not_the_creator`,
`invalid_start_day`, `needs_a_friend`, `challenge_expired`.

## Tests

Run each file in `tests/` in the SQL editor. They end in an error on purpose so that
nothing is saved: `ALL_PASSED` means success, anything else is the check that failed.
