-- AIConcept 数据库结构：表、辅助函数、行级权限（RLS）

-- ========== 表 ==========
create table public.admin_emails (
  email text primary key
);
insert into public.admin_emails (email) values ('sts@developer.com');

create table public.profiles (
  id uuid primary key references auth.users on delete cascade,
  username text not null,
  name text not null default '',
  phone text not null default '',
  phone_country text not null default 'malaysia' check (phone_country in ('malaysia', 'singapore')),
  email text not null default '',
  role text not null default 'customer' check (role in ('customer', 'agent', 'admin')),
  agent_code text unique,
  referrer_code text,
  state text not null default '',
  is_active boolean not null default true,
  avatar_url text,
  wallet_id text not null unique,
  joined_at timestamptz not null default now()
);
create unique index profiles_username_key on public.profiles (lower(username));
create index profiles_referrer_idx on public.profiles (upper(referrer_code));

-- Admin 的客户 / 代理邀请码
create table public.invite_codes (
  code text primary key,
  kind text not null check (kind in ('customer', 'agent')),
  owner_id uuid references public.profiles on delete set null
);
insert into public.invite_codes (code, kind) values ('AICC88', 'customer'), ('AICA88', 'agent');

create table public.plates (
  id uuid primary key default gen_random_uuid(),
  number text not null,
  price integer not null check (price >= 0),
  status text not null default 'available' check (status in ('available', 'reserved', 'sold')),
  is_featured boolean not null default false,
  listed_at timestamptz not null default now(),
  views integer not null default 0,
  note text not null default ''
);

create table public.auctions (
  id uuid primary key default gen_random_uuid(),
  plate_number text not null,
  starting_price integer not null check (starting_price >= 0),
  increment integer not null check (increment > 0),
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  closed_manually boolean not null default false,
  deposit integer not null default 0 check (deposit >= 0),
  created_at timestamptz not null default now()
);

create table public.bids (
  id uuid primary key default gen_random_uuid(),
  auction_id uuid not null references public.auctions on delete cascade,
  user_id uuid references public.profiles on delete set null,
  bidder_name text not null default '',
  amount integer not null,
  placed_at timestamptz not null default now()
);
create index bids_auction_idx on public.bids (auction_id, amount desc);

create table public.deposit_holds (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles on delete cascade,
  auction_id uuid not null references public.auctions on delete cascade,
  amount integer not null,
  frozen_at timestamptz not null default now(),
  unique (user_id, auction_id)
);

-- 订单（出售 / 寄卖 / 保管 / 购买 / 代理申请 / 中标订单）
create table public.applications (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('sell', 'consign', 'keep', 'buy', 'agent')),
  status text not null default 'pending' check (status in ('pending', 'contacted', 'approved', 'rejected', 'completed')),
  plate_number text not null default '',
  name text not null default '',
  phone text not null default '',
  email text not null default '',
  amount integer,
  remark text not null default '',
  state text not null default '',
  social text not null default '',
  referrer_code text not null default '',
  user_id uuid references public.profiles on delete set null,
  created_at timestamptz not null default now(),
  order_number text unique,
  auction_id uuid unique references public.auctions on delete set null,
  invoice_number text unique,
  completed_at timestamptz
);
create index applications_user_idx on public.applications (user_id);
create index applications_referrer_idx on public.applications (upper(referrer_code));

create table public.attachments (
  id uuid primary key default gen_random_uuid(),
  application_id uuid not null references public.applications on delete cascade,
  slot text not null,
  path text not null,
  is_pdf boolean not null default false,
  file_name text not null default 'photo.jpg',
  created_at timestamptz not null default now()
);

create table public.prize_pools (
  id uuid primary key default gen_random_uuid(),
  plate_number text not null,
  value integer not null default 0,
  capacity integer not null check (capacity > 0),
  base_participants integer not null default 0,
  entries_count integer not null default 0,
  draw_at timestamptz not null,
  last_join_at timestamptz not null,
  entry_fee integer not null default 0 check (entry_fee >= 0),
  winner_entry_id uuid,
  winner_user_id uuid,
  winner_code text,
  winner_order_number text,
  drawn_at timestamptz,
  created_at timestamptz not null default now()
);

create table public.prize_entries (
  id uuid primary key default gen_random_uuid(),
  pool_id uuid not null references public.prize_pools on delete cascade,
  user_id uuid not null references public.profiles on delete cascade,
  code text not null unique,
  joined_at timestamptz not null default now(),
  unique (pool_id, user_id)
);

create table public.wallet_transactions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles on delete cascade,
  wallet_id text not null,
  amount integer not null,
  created_at timestamptz not null default now(),
  from_account text not null default '',
  to_account text not null default '',
  transaction_number text not null unique,
  receipt_number text not null unique,
  purpose text not null check (purpose in ('topUp', 'refund', 'prizePool', 'listingFee', 'deposit', 'commission', 'purchase')),
  note text not null default ''
);
create index wallet_transactions_user_idx on public.wallet_transactions (user_id, created_at desc);

-- 充值 / 退款申请（由 Admin 手动入账 / 出账）
create table public.wallet_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles on delete cascade,
  kind text not null check (kind in ('topUp', 'refund')),
  amount integer not null check (amount > 0),
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected')),
  note text not null default '',
  created_at timestamptz not null default now(),
  processed_at timestamptz,
  processed_by uuid references public.profiles on delete set null
);

create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles on delete cascade,
  kind text not null check (kind in ('auctionEnding', 'outbid', 'orderUpdate', 'prizePool', 'walletTopUp', 'newListing')),
  plate text,
  order_number text,
  amount integer,
  created_at timestamptz not null default now(),
  is_read boolean not null default false
);
create index notifications_user_idx on public.notifications (user_id, created_at desc);

create table public.commissions (
  id uuid primary key default gen_random_uuid(),
  agent_id uuid not null references public.profiles on delete cascade,
  plate_number text not null default '',
  amount integer not null,
  status text not null default 'pending' check (status in ('pending', 'paid')),
  created_at timestamptz not null default now()
);

-- 法律文件同意记录（政策 20.1：用户、文件、版本、时间）
create table public.consents (
  user_id uuid not null references public.profiles on delete cascade,
  doc text not null,
  version text not null,
  accepted_at timestamptz not null default now(),
  primary key (user_id, doc, version)
);

-- 订单号 / 发票号流水
create table public.counters (
  key text primary key,
  value integer not null default 0
);

-- ========== 辅助函数 ==========
create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from profiles where id = auth.uid() and role = 'admin' and is_active);
$$;

create or replace function public.my_agent_code() returns text
language sql stable security definer set search_path = public as $$
  select upper(agent_code) from profiles where id = auth.uid() and role = 'agent';
$$;

-- ========== 行级权限 ==========
alter table public.admin_emails enable row level security;
alter table public.counters enable row level security;
alter table public.profiles enable row level security;
alter table public.invite_codes enable row level security;
alter table public.plates enable row level security;
alter table public.auctions enable row level security;
alter table public.bids enable row level security;
alter table public.deposit_holds enable row level security;
alter table public.applications enable row level security;
alter table public.attachments enable row level security;
alter table public.prize_pools enable row level security;
alter table public.prize_entries enable row level security;
alter table public.wallet_transactions enable row level security;
alter table public.wallet_requests enable row level security;
alter table public.notifications enable row level security;
alter table public.commissions enable row level security;
alter table public.consents enable row level security;

-- profiles：本人、Admin、代理看自己推荐的人
create policy profiles_select on public.profiles for select to authenticated
  using (id = auth.uid() or public.is_admin() or upper(referrer_code) = public.my_agent_code());
create policy profiles_update_own on public.profiles for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid());
create policy profiles_admin_update on public.profiles for update to authenticated
  using (public.is_admin()) with check (public.is_admin());

create policy invite_codes_select on public.invite_codes for select to authenticated
  using (owner_id = auth.uid() or public.is_admin());

-- 公开内容：车牌、竞标、出价、奖盘（未登录也可浏览）
create policy plates_read on public.plates for select to anon, authenticated using (true);
create policy plates_admin on public.plates for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy auctions_read on public.auctions for select to anon, authenticated using (true);
create policy auctions_admin on public.auctions for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy bids_read on public.bids for select to anon, authenticated using (true);
create policy prize_pools_read on public.prize_pools for select to anon, authenticated using (true);
create policy prize_pools_admin on public.prize_pools for all to authenticated using (public.is_admin()) with check (public.is_admin());

create policy prize_entries_select on public.prize_entries for select to authenticated
  using (user_id = auth.uid() or public.is_admin());

create policy holds_select on public.deposit_holds for select to authenticated
  using (user_id = auth.uid() or public.is_admin());

-- 订单：本人、Admin、推荐代理
create policy applications_select on public.applications for select to authenticated
  using (user_id = auth.uid() or public.is_admin() or upper(referrer_code) = public.my_agent_code());
create policy applications_insert on public.applications for insert to authenticated
  with check (user_id = auth.uid());
create policy applications_admin_update on public.applications for update to authenticated
  using (public.is_admin()) with check (public.is_admin());

create policy attachments_select on public.attachments for select to authenticated
  using (public.is_admin() or exists (
    select 1 from public.applications a where a.id = application_id
      and (a.user_id = auth.uid() or upper(a.referrer_code) = public.my_agent_code())));
create policy attachments_insert on public.attachments for insert to authenticated
  with check (exists (select 1 from public.applications a where a.id = application_id and a.user_id = auth.uid()));

create policy wallet_tx_select on public.wallet_transactions for select to authenticated
  using (user_id = auth.uid() or public.is_admin());
create policy wallet_requests_select on public.wallet_requests for select to authenticated
  using (user_id = auth.uid() or public.is_admin());

create policy notifications_select on public.notifications for select to authenticated
  using (user_id = auth.uid());
create policy notifications_update on public.notifications for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

create policy commissions_select on public.commissions for select to authenticated
  using (agent_id = auth.uid() or public.is_admin());
create policy commissions_admin on public.commissions for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

create policy consents_select on public.consents for select to authenticated
  using (user_id = auth.uid() or public.is_admin());
create policy consents_insert on public.consents for insert to authenticated
  with check (user_id = auth.uid());
