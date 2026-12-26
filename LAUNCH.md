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

Before sharing with the full crowd, measure admitted load and free quota consumption. The 100-account admission ceiling is provisional. Automated quota alerts and a one-device limit remain unimplemented.

The closing deadline remains January 28, 2027, 09:30 UTC. Confirm the approved one-time cleanup completes that day.
