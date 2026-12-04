-- Ilevo starter schema. Run in the Supabase SQL editor.

create table profiles (
  id uuid primary key references auth.users on delete cascade,
  full_name text,
  phone text,
  role text not null default 'renter' check (role in ('renter','agent','landlord','admin')),
  created_at timestamptz default now()
);

create table listings (
  id bigint generated always as identity primary key,
  owner_id uuid references profiles(id),
  title text not null,
  description text,
  property_type text not null,
  bedrooms int, bathrooms int,
  state text default 'Lagos', lga text, area text not null,
  rent numeric not null check (rent >= 0),
  rent_period text default 'year',
  status text not null default 'pending' check (status in ('pending','available','let','archived')),
  verified_identity boolean default false,
  verified_business boolean default false,
  verified_property boolean default false,
  inspected boolean default false,
  fees_updated_at timestamptz default now(),
  created_at timestamptz default now()
);

-- fee_status: disclosed (amount set), missing (not disclosed), review
create table listing_fees (
  id bigint generated always as identity primary key,
  listing_id bigint not null references listings(id) on delete cascade,
  category text not null check (category in ('agency','legal','caution','service','development','agreement','inspection','other')),
  amount numeric check (amount >= 0),
  fee_status text not null default 'disclosed' check (fee_status in ('disclosed','missing','review')),
  unique (listing_id, category)
);

create table fee_history (
  id bigint generated always as identity primary key,
  listing_id bigint not null references listings(id) on delete cascade,
  category text not null,
  old_amount numeric, new_amount numeric,
  reason text not null,
  changed_by uuid references profiles(id),
  changed_at timestamptz default now()
);

create table inspections (
  id bigint generated always as identity primary key,
  listing_id bigint not null references listings(id),
  renter_id uuid references profiles(id),
  renter_name text not null,
  renter_phone text not null,
  preferred_date date not null,
  preferred_time text not null,
  status text not null default 'requested' check (status in ('requested','confirmed','completed','cancelled','no_show')),
  created_at timestamptz default now()
);

create table reports (
  id bigint generated always as identity primary key,
  reporter_id uuid references profiles(id),
  listing_id bigint references listings(id),
  report_type text not null,
  details text not null check (char_length(details) >= 20),
  stage text not null default 'submitted' check (stage in ('submitted','received','investigating','info_requested','party_response','resolved','dismissed','insufficient_evidence','listing_removed','account_suspended','escalated')),
  created_at timestamptz default now()
);

create table report_evidence (
  id bigint generated always as identity primary key,
  report_id bigint not null references reports(id) on delete cascade,
  file_path text not null,
  created_at timestamptz default now()
);

create table audit_log (
  id bigint generated always as identity primary key,
  actor_id uuid, action text not null, target text, detail jsonb,
  created_at timestamptz default now()
);

-- Row Level Security
alter table profiles enable row level security;
alter table listings enable row level security;
alter table listing_fees enable row level security;
alter table fee_history enable row level security;
alter table inspections enable row level security;
alter table reports enable row level security;
alter table report_evidence enable row level security;
alter table audit_log enable row level security;

create or replace function is_admin() returns boolean language sql stable as
$$ select exists (select 1 from profiles where id = auth.uid() and role = 'admin') $$;

create policy "own profile" on profiles for select using (id = auth.uid() or is_admin());
create policy "update own profile" on profiles for update using (id = auth.uid());

create policy "public sees available listings" on listings for select using (status = 'available' or owner_id = auth.uid() or is_admin());
create policy "owners add listings" on listings for insert with check (owner_id = auth.uid());
create policy "owners edit listings" on listings for update using (owner_id = auth.uid() or is_admin());

create policy "fees follow listing" on listing_fees for select using (exists (select 1 from listings l where l.id = listing_id and (l.status = 'available' or l.owner_id = auth.uid() or is_admin())));
create policy "owners manage fees" on listing_fees for all using (exists (select 1 from listings l where l.id = listing_id and l.owner_id = auth.uid())) with check (exists (select 1 from listings l where l.id = listing_id and l.owner_id = auth.uid()));
create policy "fee history readable" on fee_history for select using (true);
create policy "owners log fee changes" on fee_history for insert with check (changed_by = auth.uid());

create policy "renters see own inspections" on inspections for select using (renter_id = auth.uid() or is_admin() or exists (select 1 from listings l where l.id = listing_id and l.owner_id = auth.uid()));
create policy "renters request inspections" on inspections for insert with check (renter_id = auth.uid());

create policy "reporters see own reports" on reports for select using (reporter_id = auth.uid() or is_admin());
create policy "signed-in users report" on reports for insert with check (reporter_id = auth.uid());
create policy "admins update reports" on reports for update using (is_admin());

create policy "own evidence" on report_evidence for select using (exists (select 1 from reports r where r.id = report_id and (r.reporter_id = auth.uid() or is_admin())));
create policy "add own evidence" on report_evidence for insert with check (exists (select 1 from reports r where r.id = report_id and r.reporter_id = auth.uid()));

create policy "admins read audit" on audit_log for select using (is_admin());

-- Create a profile row automatically when someone signs up
create or replace function handle_new_user() returns trigger language plpgsql security definer as
$$ begin insert into profiles (id, full_name) values (new.id, new.raw_user_meta_data->>'full_name'); return new; end $$;
create trigger on_auth_user_created after insert on auth.users for each row execute function handle_new_user();

-- Storage: create a PRIVATE bucket named "evidence" in the dashboard.
