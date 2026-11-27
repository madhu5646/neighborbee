# NeighborBee — Hyperlocal Task Marketplace

Live app: https://madhu5646.github.io/neighborbee/ (installable web app — Android: *Install app*, iPhone: Share → *Add to Home Screen*).

## Roles
One account, two modes (switch at the top): **Poster** and **Worker**. Admins also see an **Admin** console.

## Workflow
1. **Post** a task (category, scope, payout, schedule, locality, private address, map pin). Editable while open.
2. **Discover** — workers see tasks within 2 / 5 / 10 km, or by locality; search and category filters.
3. **Apply** — worker applies with an optional note.
4. **Select** — poster reviews applicants (rating, tasks done, skills, KYC badge) and selects one, proposing scope + fee.
5. **Chat & agree** — poster and selected worker chat; poster can adjust terms until the worker confirms.
6. **Book** — worker confirms → booking locked; other applicants are closed; exact address & directions unlock.
7. **Complete** — worker submits completion; poster confirms.
8. **Settle (90:10)** — ledger records worker payout (90%) and NeighborBee commission (10%). Poster pays both via UPI; worker confirms receipt; admin confirms commission.
9. **Rate** — both sides rate each other.

## Location privacy
| Stage | Visible |
|---|---|
| Before booking | Locality name only |
| Discovery | Approximate zone (~500 m) |
| After worker selection | Exact address + directions, selected worker only |

## Trust Centre & safety
- KYC: user uploads ID (masked Aadhaar / PAN / DL / Voter ID / Passport) + last 4 characters → admin approves → **Verified** badge.
- Disputes: Report → Review → Settle (release / refund / split / no action) → Enforce (suspend). Chat and activity logs are kept for review.
- Support desk in Profile; admin replies in the console. Suspended users can view but not post, apply or chat.

## Admin console
Overview KPIs · Users (search, suspend/restore) · KYC review · Tasks (status, chat & activity logs, cancel) · Commission & ledger · Disputes · Support desk · Settings (NeighborBee UPI ID, categories) · Access & security.

**Who can open it:** only accounts on the admin list, checked by the database on every admin action. One **owner** account manages the list (add an admin by the email of an existing account, or remove one). The owner can't be removed or suspended, only the owner can suspend an admin, and admin rights stop working while an account is suspended. Every access or settings change is written to an activity log. The same screen has the **Require KYC** switch: when on, only KYC-verified users can post or apply.

## App design
Mobile-first, modelled on quick-commerce and ride-hailing apps: bottom tab bar, locality header, **Hire / Earn** switch, category tiles and "post again" on Home, live task trackers with progress, ride-request-style task cards with one-tap **Apply**, a ride-style task screen (status banner, progress steps, helper card with call / chat / directions), and an Earnings tab for workers.

## Tech
- Front end: single-page installable web app (`index.html`, `sw.js`, `manifest.webmanifest`), Leaflet + OpenStreetMap, hosted on GitHub Pages.
- Back end: Supabase (PostgreSQL, Auth, Storage, Realtime), project `neighborbee` (Mumbai).
- All business rules are enforced in the database (row-level security + checked functions); see `schema.sql`.
- `config.js` holds the Supabase URL and public anon key.

## Not yet included (needs paid third-party services)
SMS OTP login (MSG91/Twilio), automatic KYC (DigiLocker/IDfy), payment gateway escrow (Razorpay Route), push notifications, native Play Store / App Store apps.
