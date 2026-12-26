# Sone Hmat

Mobile web pilot for the December 29, 2026 Fresher Welcome. The app closes at January 28, 2027, 09:30 UTC (4 PM Myanmar time).

## Current setup

- Supabase project: `vezmcwgcdffytudocwwq` (Singapore, Free).
- Database migrations in `supabase/migrations` have been applied. All public tables use RLS and app operations go through authenticated functions.
- GitHub repository: https://github.com/koko986/Sone-Hmat. Vercel is connected by the owner; its project is not visible to the current connector.
- Google OAuth client configuration and phone testing are pending.

## Run locally

Install packages with `npm install`, copy `.env.local.example` to `.env.local`, set the publishable key, then run `npm run dev`. The publishable key belongs in the browser; never add a service role key to `NEXT_PUBLIC_` variables.

## Google sign-in setup

In Google Cloud, create a Web OAuth client. Use the Supabase callback URL `https://vezmcwgcdffytudocwwq.supabase.co/auth/v1/callback` as an authorized redirect URI. Enter the client ID and secret in Supabase Authentication → Providers → Google. In Supabase Authentication → URL Configuration, add the deployed Vercel URL and `http://localhost:3000` to the redirect allow list. Test sign-in and return visits on iOS Safari and Android Chrome before sharing the QR link.

## Roster

`import_roster` accepts a JSON array of `{registration_number, student_name, batch}` objects in batches of at most 1,000. Only the organizer account can call it. The roster should be checked and imported privately after its format is known. Student approval requires a matching roster registration number plus a manual identity check.

## Launch gates

1. Deploy a free Vercel project and set the two `NEXT_PUBLIC_SUPABASE_*` variables.
2. Configure Google OAuth; sign in with two phones.
3. Import a synthetic roster and test student approval, Guest access, matching compatibility, rematching, old chat sending, block and selected-message reporting.
4. Test duplicate requests, weak networks, and load with the 100 admitted-account cap. Lower the cap if performance or free usage requires it.
5. Check the organizer dashboard and Supabase free usage daily. The organizer can pause matching and sending.
6. Verify the installed one-time cleanup completes at January 28, 2027, 09:30 UTC. It runs at the first minute tick at or after the deadline and removes its own schedule after success. Server checks reject late signup, matching, sending, and reporting independently.

## Known limits

The open chat uses Supabase Realtime with a 30-second recovery fetch; matching state polls every 15 seconds. Chat loads the first 500 messages and has no pagination yet. The waiting room requires a manual retry. Admission is per account, without a one-device limit. Quota warnings are not automated. Burmese translation needs native-speaker review. Do not launch until the Google sign-in, privacy, lifecycle, and mobile checks pass.
