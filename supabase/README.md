# Backend

Supabase project **GymShift** (`ualbbveupbppxlgviggy`, eu-west-1). It shares nothing with the older Expo app's project.

## Phases

1. **Accounts and challenges**: database done and the app uses it, through `GymSwift/Backend`.
2. Check-ins: private photo, server time, one visit counts in every challenge.
3. Crew: chat, reactions, nudges.
4. Results: ranking, winner, who pays, rematch, all computed on the server.
5. Notifications. Account deletion works; still missing: revoking the Apple token and deleting stored photos.

## Rules in phase 1

- Rules are fixed from creation. To change them, cancel and create another challenge.
- A challenge starts at 00:00 on the Monday after it was created, in its creator's timezone.
- 2 to 8 people. With fewer than 2 on day one its status is `not_started`.
- Joining is accepting the rules. Nobody joins, leaves or cancels after the start.
- Seeing an invite requires being signed in; 20 code lookups per person every 15 minutes.
- Only members can read a challenge, its crew, and their names and photos.

## API for signed-in people

| Call | Result |
|---|---|
| `rpc/create_challenge` | The new challenge, with its code |
| `rpc/preview_invite` | The rules, or no rows if the code doesn't exist |
| `rpc/join_challenge` | The challenge id, or null if the code doesn't exist |
| `rpc/leave_challenge`, `rpc/cancel_challenge` | Nothing; cancelling is for the creator |
| `challenges?select=*,challenge_status,challenge_members(*,profiles(*))` | My challenges |
| `rpc/delete_account` | Nothing; deletes the signed-in person |
| `profiles` | Read; update your own `display_name` and `avatar_path` |
| `avatars` bucket | Your photo goes in `<your user id>/` (2 MB; JPEG, PNG or HEIC) |

Errors to handle: `not_signed_in`, `invalid_timezone`, `too_many_attempts`, `challenge_cancelled`,
`challenge_already_started`, `challenge_full`, `challenge_not_found`, `creator_must_cancel`.

## Tests

Run each file in `tests/` in the SQL editor. They end in an error on purpose so that
nothing is saved: `ALL_PASSED` means success, anything else is the check that failed.
