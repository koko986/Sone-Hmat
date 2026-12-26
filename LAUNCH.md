# Redesign verification

Live app: https://sone-hmat.vercel.app

Verified in the deployed app at 390 × 844:
- Chats, Discover, Profile and full-screen conversation render separately.
- Original logo, illustrated avatars, dark teal theme and English interface are present.
- Existing account and conversation survived migration to self-selected Student/Outsider labels.
- Profile save returns to Chats.
- Sign-out and Google sign-in return a complete account directly to Chats.
- Existing messages load in the new conversation screen.
- An unsent test draft survives page refresh; the test draft was cleared afterward.
- Chat options expose blocking and selected-message reporting.

Authenticated database rehearsal passed for profile selection, participant label privacy, preserved conversation access, paginated messages and denial of organizer endpoints. Synthetic fixtures were rolled back. TypeScript, production build and Vercel deployment passed for the initial redesign.

Reports are reviewed privately in Supabase. Student verification and the roster import are no longer launch dependencies.

## Offline matching and notifications update

- Authenticated database regression passed: an opted-in account without an admission lease remained queued, an online account matched it, and its stored message could be recovered. All fixtures were rolled back.
- Live mobile browser automatically reopened the existing conversation after a rematch; a labelled rehearsal message was saved through the UI.
- The deployed search has a rotating radar, orbiting dots and a reduced-motion fallback.
- A database cap check with 101 synthetic attempts stopped admission at 100 total accounts. Fixtures were rolled back. This is not a network load benchmark.
- Push transport rejected unauthenticated requests and accepted private dispatch. A disposable expired subscription was processed and removed, and its test account was deleted afterward.
- Actual phone notification registration failed at the browser-provider connection step after permission. The UI now times out with specific recovery instructions. No real device subscription is registered, and background alert receipt is not verified. In-app unread markers and new-message banners remain available.
- The phone account replied to the labelled rehearsal message; the browser received that reply. Two-way real-account chat and rematching are verified. Google sign-out/sign-in and profile saving passed again after notification support was added. A fresh second-account first-time onboarding flow has not been directly observed in the browser; profile validation and incomplete-account contracts were covered by database tests.

Before sharing with the full crowd, measure admitted load and free quota consumption. The 100-account admission ceiling is provisional. Automated quota alerts and a one-device limit remain unimplemented.

The closing deadline remains January 28, 2027, 09:30 UTC. Confirm the approved one-time cleanup completes that day.
