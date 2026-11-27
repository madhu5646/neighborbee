# NeighborBee

Connecting neighbours, completing tasks. Post a small job with a payout, a neighbour nearby accepts it, and you pay them directly when it's done.

**Live app:** https://madhu5646.github.io/neighborbee/

## Install
- Android (Chrome): open the link, tap **Install app**
- iPhone (Safari): Share → **Add to Home Screen**
- Windows/Mac (Chrome/Edge): install icon in the address bar

## How it works
1. Create an account (email + password), add your mobile number and area.
2. **Post** a task: title, payout, time, details, and drop a pin on the map.
3. Neighbours in **Worker Mode** see open tasks sorted by distance and accept one.
4. Poster and worker can see each other's phone number once the task is accepted.
5. Worker marks it done → poster pays directly (UPI/cash) and confirms → both rate each other.
6. **Profile** shows earnings (only confirmed tasks), tasks done and rating.

NeighborBee never holds money.

## Tech
- Front end: one-page installable web app (`index.html`, `sw.js`, `manifest.webmanifest`), Leaflet + OpenStreetMap map, hosted on GitHub Pages.
- Back end: Supabase (PostgreSQL + Auth + Realtime), project `neighborbee` (Mumbai).
- Database rules: `schema.sql` — row-level security, phone numbers private, job status changes only through checked functions.
- Connection settings: `config.js` (project URL + public anon key).

## Next
- Own email service (Resend/SMTP) so "Confirm email" can be switched back on.
- Phone OTP login, push notifications, Flutter Play Store app, payments via a gateway.
