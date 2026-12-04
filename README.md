# Ilevo

Know Before You Rent. A rental site for Lagos that shows rent plus every disclosed fee, says what was actually verified, and lets renters request inspections and report problems.

Status: front end demo with sample listings. Forms do not send data yet.

## Run it locally
Open `index.html` in a browser. No build step.

## Put it online with GitHub Pages
1. Push this folder to a new GitHub repository.
2. Repository Settings > Pages.
3. Source: Deploy from a branch. Branch: `main`, folder `/ (root)`. Save.
4. After a minute the site is at `https://<your-username>.github.io/<repo-name>/`.

## Connect the database (later)
1. Create a free project at supabase.com.
2. Open the SQL editor and run `supabase/schema.sql`.
3. Copy the project URL and anon key from Project Settings > API.
4. Replace the sample listings array in `index.html` with a fetch from Supabase, and make the inspection and report forms insert rows.

Only the anon key goes in the front end. Never commit the service role key.

## Before real use
- Replace sample listings with real ones.
- Show a verification badge only for checks that were actually done.
- Add Terms of Service and Privacy Policy pages.
