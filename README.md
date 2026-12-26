# Sone Hmat

Mobile social chat for Fresher Welcome. Live: https://sone-hmat.vercel.app

## Flow

Google sign-in → first-time profile setup → Chats. Discover starts mutual matching; Profile and Account & safety are separate screens. Returning accounts with complete profiles open Chats directly.

After Find a match, the user stays in the matching pool while offline until paired or cancelled. Offline recipients can receive stored messages. Matching remains mutual and excludes blocked or suspended accounts. Search shows a rotating radar animation with a reduced-motion fallback.

Student and Outsider are self-selected labels. There is no app organizer role, roster import, verification badge or approval workflow. Public profiles expose only nickname and participant type. Original illustrated avatars keep Google profile photos private.

## Run

Use Node 22+, run `npm install`, then `npm run dev`. The Supabase URL and public publishable key have project defaults in `lib/supabase.ts`; override them using the variables in `.env.local.example`. Never expose a service role key in the browser. Run `npm run typecheck` and `npm run build` before deployment. GitHub Actions checks both; pushing main triggers Vercel.

## Database

Supabase project: `vezmcwgcdffytudocwwq` (Singapore). Migrations are in `supabase/migrations`. Migration 008 adds participant types, profile/state APIs and cursor-based message history; it disables app organizer privileges while preserving existing conversations and private reports. Legacy verification records remain private until the agreed cleanup deadline.

Google OAuth uses callback `https://vezmcwgcdffytudocwwq.supabase.co/auth/v1/callback`. Supabase Site URL and allowed redirect both use `https://sone-hmat.vercel.app`. OAuth audience is External / In production.

## Private report review

Review `public.reports` through the authenticated Supabase dashboard. It contains the complaint and only reporter-selected message evidence. No attendee policy permits browsing reports or the roster. Blocking prevents matching and sending in both directions. To suspend an account, use the Supabase dashboard to set its profile `suspended` field; database checks reject further actions. There is no moderation dashboard in the app.

## Operations

The admission ceiling is 100 accounts and remains provisional until load measurement. Waiting users have no Realtime subscription. Only the open conversation subscribes to message notifications; stored fetches recover missed messages. The app fetches history in pages of 60. Drafts, retry IDs and unread cursors are stored per account and conversation in the browser. Unread status is device-local and is not a read receipt.

Check free quotas in Supabase. Set `public.app_control.paused` to true through the Supabase dashboard to pause matching and sending. Automated quota alerts and a one-device admission limit are not implemented.

## Browser notifications

Users opt in using Enable notifications. Profile → Account & safety shows status, a test control and an off control. Browser permission cannot be enabled automatically. On iPhone/iPad, install the app to the Home Screen and open it there. Permission/provider timeouts explain stalled setup instead of leaving an endless spinner.

Web Push runs through `supabase/functions/push-delivery`. `public.push_config` stores the private VAPID key and dispatcher token behind RLS and revoked attendee privileges; no secret is in the repository. Only the public key is returned to authenticated clients. The Edge Function authenticates the database dispatch token itself. Notification payloads contain generic text, not message content. Browser endpoints are validated against known push providers.

Message and match triggers enqueue deliveries. An asynchronous database dispatch and bounded retry job handle delivery; expired subscriptions are removed. Service-worker notification clicks open the relevant conversation. Provider acceptance does not guarantee that the OS displays a notification. Delivery records and device subscriptions are included in the January 28 cleanup.

The push Edge Function is deployed separately from Vercel; redeploy it after changing its source. Its Deno source is excluded from Next.js type checking and validated by Supabase deployment. Public browser code uses `public/sw.js`.

Signup, matching and sending close at January 28, 2027, 09:30 UTC (4 PM Myanmar time). The approved one-time cleanup job checks the deadline every minute, invokes cleanup once eligible, and removes its own schedule after success. Verify completion that day. App account deletion is also available under Profile → Account & safety.

## Brand

Primary color: `#006d75`; dark charcoal surfaces and mint accents. Original vector logo: `public/logo.svg`. Original vector portraits: `public/avatar-0.svg` through `public/avatar-2.svg`. Phosphor supplies interface icons.
