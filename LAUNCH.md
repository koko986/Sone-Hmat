# Launch rehearsal

Live app: https://sone-hmat.vercel.app

Verified on December 26, 2026:
- Production deployment and GitHub TypeScript/build checks passed.
- Google OAuth is In production. Site URL and allowed redirect use the production app origin.
- Organizer Google login returns to the app; session survives refresh.
- Organizer dashboard data request and pause/resume succeed. Activity restored to running.
- Two temporary accounts passed the database rehearsal: admission, mutual matching, two-way chat, retry deduplication, sending in old chats while searching, selected-message report, blocking both directions while retaining history, and attendee rejection from organizer tools. All synthetic data was rolled back.
- Public privacy notice is deployed. Private roster import UI includes file size, row count and duplicate checks; the database independently restricts import to organizers.

Still required before attendee launch:
- Finish the phone/browser matching and chat test with two real Google accounts.
- Import the official roster after inspecting its format and checking student identity procedures.
- Measure admitted load and free usage; the configured 100 admitted accounts is provisional, not a tested capacity guarantee.
- Review Burmese wording and mobile keyboard behavior.

Operating checks: monitor free Supabase quotas in the dashboard; pause activity from the organizer panel if needed. Automatic quota alerts and one-device admission are not implemented.

The one-time cleanup job checks the deadline each minute and removes its own schedule after successful deletion at or after January 28, 2027, 09:30 UTC. Verify cleanup completion that day.
