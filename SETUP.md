# Dex's Dog Walking Services — setup guide

This is a complete React website starter with a Supabase-backed customer area, booking requests, owner approval workflow, private walk-media storage, and row-level security policies.

## Before you begin

You need a computer, an email address, and free accounts at:
- Node.js: https://nodejs.org/ (choose the LTS version)
- Supabase: https://supabase.com/
- Vercel: https://vercel.com/

**Important:** The website is currently in preview mode until you connect Supabase. The source code is included; I cannot create accounts in your name, accept terms for you, or publish it to a domain without your account access.

## 1. Create the Supabase backend

1. Sign in to Supabase and click **New project**.
2. Name it `dex-dog-walking`, choose a database password and save it somewhere private.
3. Choose a nearby region and create the project.
4. In the project, open **SQL Editor** → **New query**.
5. Open `supabase/schema.sql` from this folder, copy all of it, paste it into the SQL editor, and click **Run**.
6. Open **Project Settings** → **API** (or **Data API**) and copy the Project URL and the publishable/anon key. These are intended for browser use when protected by the policies in the SQL file. Never use the `service_role` key in the website.

## 2. Create your owner account

1. Run the website locally (next section), open **Login**, and create your account using the email you want to use as the owner.
2. In Supabase, open **Authentication** → **Users** and copy your user UUID.
3. Open **SQL Editor** and run this, replacing the sample UUID with your own:
   ```sql
   update public.profiles
   set role = 'admin'
   where id = 'PASTE-YOUR-USER-UUID-HERE';
   ```
4. Sign out of the website and sign back in. You should see the Owner Dashboard.
5. Never share your owner login or promote anyone else's account unless you intend to give them admin access.

## 3. Run the website on your computer

1. Install Node.js LTS from https://nodejs.org/.
2. Unzip this project folder.
3. Open the folder in a terminal. On Windows, open the folder in File Explorer, click the address bar, type `cmd`, and press Enter.
4. Run:
   ```bash
   npm install
   ```
5. Copy `.env.example` and name the copy `.env`.
6. Open `.env` in Notepad. Replace the two example values with your Supabase Project URL and publishable/anon key:
   ```env
   VITE_SUPABASE_URL=https://your-project.supabase.co
   VITE_SUPABASE_ANON_KEY=your-publishable-or-anon-key
   ```
7. Save the file, then run:
   ```bash
   npm run dev
   ```
8. Open the local address printed in the terminal (usually http://localhost:5173).

## 4. Deploy with Vercel

1. Create a GitHub account if you do not have one.
2. Create a new GitHub repository and upload the contents of this project folder.
3. Sign in to Vercel using GitHub and click **Add New → Project**.
4. Import your `dex-dog-walking` repository.
5. Framework preset: **Vite**. Build command: `npm run build`. Output directory: `dist`.
6. In Vercel Project → **Settings → Environment Variables**, add:
   - `VITE_SUPABASE_URL` = your Supabase project URL
   - `VITE_SUPABASE_ANON_KEY` = your publishable/anon key
7. Deploy. If you change environment variables later, redeploy.
8. In Supabase → **Authentication → URL Configuration**, set your Vercel site URL as the Site URL and add it to Redirect URLs. This is important for email confirmations and password resets.
9. To use a custom domain, buy a domain from a registrar, then add it under Vercel → Project → Settings → Domains and follow the DNS instructions Vercel displays.

## Privacy and security notes

- The public site only displays Arlington, Texas and the Instagram handle. It does not publish a home address or personal phone number.
- Customer data tables use Row Level Security. The walk-media bucket is private; media is opened using short-lived signed links.
- Only an admin can approve/decline bookings or upload walk media. Customer requests start as `pending`.
- Admin access is assigned manually in Supabase by changing your profile role. There is no public admin sign-up.
- The browser key is not a secret; security depends on Supabase RLS. Never put the service-role key in `.env`, frontend code, GitHub, or Vercel browser environment variables.
- Cash App credentials are deliberately not hard-coded or publicly displayed. Share payment details privately after a booking is approved.
- HTTPS is provided by Vercel after deployment.

## What is implemented, and what still needs finishing

Included:
- Responsive home, services, pricing, booking, updates, reviews, about, contact, FAQ, login/register/reset, and dashboard routes.
- Supabase Auth integration, customer profiles, dog profiles, booking requests, admin approve/decline, private upload bucket, customer walk update viewing, review submission, and SQL data model for payment records/settings.
- Pending-by-default booking requests and server-side row-level security.

Not yet fully implemented:
- A full admin interface for customer management, availability calendar, promotions, review moderation, payment entry, and business statistics.
- Customer-facing payment history UI and notification delivery (email/SMS/push).
- A complete booking reschedule workflow and dedicated cancellation review queue.
- Automated end-to-end testing against a live Supabase project. Those require your real Supabase project and owner account.

Please test with a second customer account before accepting real bookings. Do not treat the site as production-ready until the remaining items above are completed and the live permissions are checked.
