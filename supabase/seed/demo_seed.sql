-- 示范资料（给客户展示用）。所有示范帐号邮箱都是 *@demo.aiconcept.my，其余资料记录在 demo.records，
-- 用 demo_cleanup.sql 可一键清除。时间都以"现在"为基准，进行中的竞标在执行后几天内都是进行中。
-- 示范帐号密码统一为 Demo@2026。

create schema if not exists demo;
revoke all on schema demo from public, anon, authenticated;
create table if not exists demo.records (tbl text not null, id uuid not null);

create or replace function pg_temp.uid(p text) returns uuid language sql as
  $$ select id from public.profiles where username = p $$;

create or replace function pg_temp.track(p_tbl text, p_id uuid) returns uuid language sql as
  $$ insert into demo.records values (p_tbl, p_id) returning id $$;

-- 钱包流水（日期、交易号与日期一致）
create or replace function pg_temp.tx(p_user text, p_amount int, p_purpose text, p_note text, p_at timestamptz,
                                       p_from text default null, p_to text default null) returns void language plpgsql as $$
declare v_wallet text; v_day text := to_char(p_at at time zone 'Asia/Kuala_Lumpur', 'YYYYMMDD'); v_id uuid;
begin
  select wallet_id into v_wallet from public.profiles where username = p_user;
  insert into public.wallet_transactions (user_id, wallet_id, amount, created_at, from_account, to_account,
                                          transaction_number, receipt_number, purpose, note)
  values (pg_temp.uid(p_user), v_wallet, p_amount, p_at,
          coalesce(p_from, case when p_amount >= 0 then 'FPX' else v_wallet end),
          coalesce(p_to, case when p_amount >= 0 then v_wallet else 'AIC 0000 0001' end),
          'TX' || v_day || public.random_digits(8), 'RC' || v_day || public.random_digits(6), p_purpose, p_note)
  returning id into v_id;
  perform pg_temp.track('wallet_transactions', v_id);
end $$;

-- 订单（指定日期与订单号，避免占用正式的流水号）
create or replace function pg_temp.app(p_user text, p_kind text, p_status text, p_plate text, p_amount int,
                                        p_at timestamptz, p_seq int, p_remark text default '',
                                        p_auction uuid default null, p_invoice text default null,
                                        p_completed timestamptz default null) returns uuid language plpgsql as $$
declare p public.profiles; v_prefix text; v_id uuid;
begin
  select * into p from public.profiles where username = p_user;
  v_prefix := case p_kind when 'sell' then 'SL' when 'consign' then 'SS' when 'keep' then 'MT'
                          when 'buy' then case when p_auction is null then 'BY' else 'WB' end else 'AG' end;
  insert into public.applications (kind, status, plate_number, name, phone, email, amount, remark, state, social,
                                   referrer_code, user_id, created_at, order_number, auction_id, invoice_number, completed_at)
  values (p_kind, p_status, p_plate, p.name, '+60 ' || p.phone, p.email, p_amount, p_remark, p.state, '',
          coalesce(p.referrer_code, ''), p.id, p_at,
          v_prefix || '-' || to_char(p_at at time zone 'Asia/Kuala_Lumpur', 'YYYYMMDD') || '-' || lpad(p_seq::text, 4, '0'),
          p_auction, p_invoice, p_completed)
  returning id into v_id;
  return pg_temp.track('applications', v_id);
end $$;

create or replace function pg_temp.bid(p_auction uuid, p_user text, p_amount int, p_at timestamptz, p_deposit int)
returns void language plpgsql as $$
begin
  insert into public.bids (auction_id, user_id, bidder_name, amount, placed_at)
  select p_auction, id, name, p_amount, p_at from public.profiles where username = p_user;
  if p_deposit > 0 then
    insert into public.deposit_holds (user_id, auction_id, amount, frozen_at)
    values (pg_temp.uid(p_user), p_auction, p_deposit, p_at) on conflict (user_id, auction_id) do nothing;
  end if;
end $$;

do $$
declare
  pw text := extensions.crypt('Demo@2026', extensions.gen_salt('bf'));
  u record; v_id uuid; v_now timestamptz := now();
  a_w8 uuid; a_vip uuid; a_jjj uuid; a_bmw uuid; a_kl uuid; v_pool uuid;
begin
  if exists (select 1 from auth.users where email like '%@demo.aiconcept.my') then
    raise exception '示范资料已经存在，请先执行 demo_cleanup.sql';
  end if;
  perform set_config('app.system', 'on', true);

  -- ========== 用户：先建代理，再建客户（客户用代理编号注册，成为该代理推荐的客户） ==========
  for u in select * from (values
      ('kelvinong',   'Kelvin Ong',      '123388101', 'Selangor',        'AICC88', 'AC901', 60),
      ('farahaziz',   'Farah Aziz',      '173388102', 'Johor',           'AICC88', 'AC902', 45),
      ('tanweiming',  'Tan Wei Ming',    '163388103', 'Kuala Lumpur',    'AC901',  null,    30),
      ('limmeiling',  'Lim Mei Ling',    '123388104', 'Pulau Pinang',    'AC901',  null,    28),
      ('ahmadfaizal', 'Ahmad Faizal',    '193388105', 'Selangor',        'AC902',  null,    25),
      ('nurulaisyah', 'Nurul Aisyah',    '113388106', 'Johor',           'AC902',  null,    21),
      ('rajeshkumar', 'Rajesh Kumar',    '143388107', 'Perak',           'AICC88', null,    18),
      ('wongkarhoe',  'Wong Kar Hoe',    '163388108', 'Kuala Lumpur',    'AC901',  null,    15),
      ('sitihajar',   'Siti Hajar',      '133388109', 'Melaka',          'AICC88', null,    12),
      ('leejunhao',   'Lee Jun Hao',     '123388110', 'Selangor',        'AC901',  null,     9),
      ('chongkayan',  'Chong Ka Yan',    '173388111', 'Sabah',           'AICC88', null,     6),
      ('hafizrahman', 'Muhammad Hafiz',  '193388112', 'Kedah',           'AC902',  null,     3)
    ) t(username, name, phone, state, code, agent_code, days)
  loop
    v_id := gen_random_uuid();
    insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
                            raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
                            confirmation_token, recovery_token, email_change_token_new, email_change,
                            email_change_token_current, phone_change, phone_change_token, reauthentication_token)
    values ('00000000-0000-0000-0000-000000000000', v_id, 'authenticated', 'authenticated',
            u.username || '@demo.aiconcept.my', pw, v_now - make_interval(days => u.days),
            '{"provider": "email", "providers": ["email"]}',
            jsonb_build_object('username', u.username, 'phone', u.phone, 'phone_country', 'malaysia', 'invite_code', u.code),
            v_now - make_interval(days => u.days), v_now, '', '', '', '', '', '', '', '');
    insert into auth.identities (provider_id, user_id, identity_data, provider, created_at, updated_at)
    values (v_id::text, v_id, jsonb_build_object('sub', v_id::text, 'email', u.username || '@demo.aiconcept.my', 'email_verified', true),
            'email', v_now - make_interval(days => u.days), v_now);
    update public.profiles set name = u.name, state = u.state, joined_at = v_now - make_interval(days => u.days),
      role = case when u.agent_code is null then role else 'agent' end,
      agent_code = coalesce(u.agent_code, agent_code)
    where id = v_id;
  end loop;

  -- 条款同意：照正式帐号已同意的文件版本，登录示范帐号时不会再弹出同意页
  insert into public.consents (user_id, doc, version, accepted_at)
  select p.id, c.doc, c.version, p.joined_at
  from public.profiles p cross join (select distinct doc, version from public.consents) c
  where p.email like '%@demo.aiconcept.my'
  on conflict do nothing;

  -- ========== 车牌 ==========
  alter table public.plates disable trigger plates_new_listing;
  insert into public.plates (number, price, status, is_featured, listed_at, views, note)
  select n, pr, st, f, v_now - make_interval(days => d), vw, '' from (values
      ('WVV 8888', 388000, 'available', true,   2, 1520),
      ('VIP 1',    280000, 'available', true,   5, 2310),
      ('BMW 7',    168000, 'available', true,   1,  980),
      ('PKR 1',    128000, 'available', true,   3, 1204),
      ('MAS 2',     66000, 'available', false, 11,  702),
      ('JJJ 9',     45000, 'available', false,  8,  640),
      ('WXY 88',    32800, 'available', false,  4,  512),
      ('VEE 6666',  26800, 'available', false,  7,  301),
      ('SAB 777',   23800, 'available', false,  6,  388),
      ('VAA 168',   18800, 'reserved',  false, 12,  455),
      ('JQB 1688',   8800, 'available', false,  9,  220),
      ('WTT 33',     5800, 'available', false, 14,  150),
      ('KL 9',      98000, 'sold',      false, 20, 1800),
      ('BLU 3',     15800, 'sold',      false, 25,  830)
    ) t(n, pr, st, f, d, vw);
  insert into demo.records select 'plates', id from public.plates
    where number in ('WVV 8888','VIP 1','BMW 7','PKR 1','MAS 2','JJJ 9','WXY 88','VEE 6666','SAB 777','VAA 168',
                     'JQB 1688','WTT 33','KL 9','BLU 3');
  alter table public.plates enable trigger plates_new_listing;

  -- ========== 钱包：充值（出价保证金和奖池参与费需要余额） ==========
  perform pg_temp.tx('tanweiming',  10000, 'topUp', 'FPX', v_now - interval '29 days');
  perform pg_temp.tx('tanweiming',   5000, 'topUp', 'FPX', v_now - interval '10 days');
  perform pg_temp.tx('limmeiling',   8000, 'topUp', 'FPX', v_now - interval '27 days');
  perform pg_temp.tx('ahmadfaizal', 12000, 'topUp', 'FPX', v_now - interval '24 days');
  perform pg_temp.tx('nurulaisyah',  5000, 'topUp', 'FPX', v_now - interval '20 days');
  perform pg_temp.tx('rajeshkumar',  5000, 'topUp', 'Manual credit', v_now - interval '17 days');
  perform pg_temp.tx('rajeshkumar',  6000, 'topUp', 'FPX', v_now - interval '9 days');
  perform pg_temp.tx('wongkarhoe',  10000, 'topUp', 'FPX', v_now - interval '14 days');
  perform pg_temp.tx('sitihajar',    3000, 'topUp', 'FPX', v_now - interval '11 days');
  perform pg_temp.tx('leejunhao',    9000, 'topUp', 'FPX', v_now - interval '8 days');
  perform pg_temp.tx('chongkayan',   2500, 'topUp', 'FPX', v_now - interval '5 days');
  perform pg_temp.tx('hafizrahman',  1000, 'topUp', 'FPX', v_now - interval '2 days');
  perform pg_temp.tx('limmeiling',   -500, 'refund', '', v_now - interval '6 days', null, 'Bank');

  -- ========== 竞标 ==========
  -- W 8：进行中，3 天后结束（Wong Kar Hoe 领先，Tan Wei Ming 被超价）
  insert into public.auctions (plate_number, starting_price, increment, starts_at, ends_at, deposit, created_at)
  values ('W 8', 50000, 1000, v_now - interval '2 days', v_now + interval '3 days', 2000, v_now - interval '3 days')
  returning id into a_w8;
  perform pg_temp.track('auctions', a_w8);
  perform pg_temp.bid(a_w8, 'rajeshkumar', 50000, v_now - interval '46 hours', 2000);
  perform pg_temp.bid(a_w8, 'tanweiming',  52000, v_now - interval '40 hours', 2000);
  perform pg_temp.bid(a_w8, 'limmeiling',  53000, v_now - interval '30 hours', 2000);
  perform pg_temp.bid(a_w8, 'rajeshkumar', 55000, v_now - interval '26 hours', 2000);
  perform pg_temp.bid(a_w8, 'wongkarhoe',  56000, v_now - interval '20 hours', 2000);
  perform pg_temp.bid(a_w8, 'tanweiming',  58000, v_now - interval '12 hours', 2000);
  perform pg_temp.bid(a_w8, 'leejunhao',   60000, v_now - interval '8 hours', 2000);
  perform pg_temp.bid(a_w8, 'limmeiling',  61000, v_now - interval '5 hours', 2000);
  perform pg_temp.bid(a_w8, 'tanweiming',  63000, v_now - interval '3 hours', 2000);
  perform pg_temp.bid(a_w8, 'wongkarhoe',  65000, v_now - interval '90 minutes', 2000);

  -- VIP 88：进行中，1 天 5 小时后结束（Tan Wei Ming 领先）
  insert into public.auctions (plate_number, starting_price, increment, starts_at, ends_at, deposit, created_at)
  values ('VIP 88', 20000, 500, v_now - interval '1 day', v_now + interval '29 hours', 1000, v_now - interval '2 days')
  returning id into a_vip;
  perform pg_temp.track('auctions', a_vip);
  perform pg_temp.bid(a_vip, 'sitihajar',   20000, v_now - interval '20 hours', 1000);
  perform pg_temp.bid(a_vip, 'chongkayan',  20500, v_now - interval '16 hours', 1000);
  perform pg_temp.bid(a_vip, 'ahmadfaizal', 21500, v_now - interval '10 hours', 1000);
  perform pg_temp.bid(a_vip, 'sitihajar',   22000, v_now - interval '6 hours', 1000);
  perform pg_temp.bid(a_vip, 'tanweiming',  23000, v_now - interval '2 hours', 1000);

  -- JJJ 1：即将开始（2 天后开始）
  insert into public.auctions (plate_number, starting_price, increment, starts_at, ends_at, deposit, created_at)
  values ('JJJ 1', 30000, 1000, v_now + interval '2 days', v_now + interval '7 days', 1500, v_now - interval '1 day')
  returning id into a_jjj;
  perform pg_temp.track('auctions', a_jjj);

  -- BMW 1：3 天前结束，Ahmad Faizal 中标，订单已联系
  insert into public.auctions (plate_number, starting_price, increment, starts_at, ends_at, deposit, created_at)
  values ('BMW 1', 80000, 2000, v_now - interval '7 days', v_now - interval '3 days', 3000, v_now - interval '8 days')
  returning id into a_bmw;
  perform pg_temp.track('auctions', a_bmw);
  perform pg_temp.bid(a_bmw, 'leejunhao',   80000, v_now - interval '6 days', 3000);
  perform pg_temp.bid(a_bmw, 'rajeshkumar', 84000, v_now - interval '5 days', 3000);
  perform pg_temp.bid(a_bmw, 'leejunhao',   88000, v_now - interval '4 days 6 hours', 3000);
  perform pg_temp.bid(a_bmw, 'ahmadfaizal', 92000, v_now - interval '3 days 2 hours', 3000);
  perform pg_temp.app('ahmadfaizal', 'buy', 'contacted', 'BMW 1', 92000, v_now - interval '3 days', 1, 'Auction win', a_bmw);

  -- KL 168：10 天前结束，Nurul Aisyah 中标，已完成（有发票）
  insert into public.auctions (plate_number, starting_price, increment, starts_at, ends_at, deposit, created_at)
  values ('KL 168', 15000, 500, v_now - interval '14 days', v_now - interval '10 days', 1000, v_now - interval '15 days')
  returning id into a_kl;
  perform pg_temp.track('auctions', a_kl);
  perform pg_temp.bid(a_kl, 'nurulaisyah', 15000, v_now - interval '13 days', 1000);
  perform pg_temp.bid(a_kl, 'limmeiling',  16000, v_now - interval '12 days', 1000);
  perform pg_temp.bid(a_kl, 'nurulaisyah', 17500, v_now - interval '11 days', 1000);
  perform pg_temp.app('nurulaisyah', 'buy', 'completed', 'KL 168', 17500, v_now - interval '10 days', 1, 'Auction win',
                      a_kl, 'INV-2026-9001', v_now - interval '8 days');

  -- ========== 其他订单（各种类型与状态） ==========
  perform pg_temp.app('tanweiming',  'sell',    'pending',   'WTT 2',  12000, v_now - interval '2 days', 1,
                      'Plate in good condition, prefer quick sale.');
  perform pg_temp.app('limmeiling',  'consign', 'contacted', 'PNG 8',  35000, v_now - interval '5 days', 1);
  perform pg_temp.app('rajeshkumar', 'keep',    'approved',  'PKA 99', null,  v_now - interval '8 days', 1,
                      'Keep for 12 months.');
  perform pg_temp.app('tanweiming',  'buy',     'contacted', 'VAA 168', 18800, v_now - interval '4 days', 1);
  perform pg_temp.app('wongkarhoe',  'buy',     'completed', 'KL 9',   98000, v_now - interval '15 days', 1, '',
                      null, 'INV-2026-9002', v_now - interval '12 days');
  perform pg_temp.app('leejunhao',   'buy',     'completed', 'BLU 3',  15800, v_now - interval '7 days', 1, '',
                      null, 'INV-2026-9003', v_now - interval '6 days');
  perform pg_temp.app('sitihajar',   'agent',   'pending',   '',       null,  v_now - interval '1 day', 1,
                      'I have 5 years of experience in car plate trading.');
  perform pg_temp.app('ahmadfaizal', 'sell',    'rejected',  'JHR 5',   9000, v_now - interval '10 days', 1);
  perform pg_temp.app('chongkayan',  'sell',    'pending',   'SAA 1',  66000, v_now - interval '6 hours', 1);
  perform pg_temp.app('nurulaisyah', 'consign', 'approved',  'WQX 3',  22000, v_now - interval '3 days', 1);

  -- ========== 奖池：进行中，4 天后截止，5 天后开奖 ==========
  insert into public.prize_pools (plate_number, value, capacity, base_participants, entries_count, draw_at, last_join_at,
                                  entry_fee, created_at)
  values ('WWW 8', 18888, 500, 128, 0, v_now + interval '5 days', v_now + interval '4 days', 50, v_now - interval '3 days')
  returning id into v_pool;
  perform pg_temp.track('prize_pools', v_pool);
  for u in select * from (values ('tanweiming', 60), ('limmeiling', 55), ('rajeshkumar', 50), ('wongkarhoe', 44),
                                 ('sitihajar', 30), ('leejunhao', 26), ('chongkayan', 20), ('hafizrahman', 4)) t(username, hours)
  loop
    insert into public.prize_entries (pool_id, user_id, code, joined_at)
    values (v_pool, pg_temp.uid(u.username),
            'AI-' || (select string_agg(substr('ABCDEFGHJKLMNPQRSTUVWXYZ23456789', floor(random() * 32)::int + 1, 1), '')
                      from generate_series(1, 6)),
            v_now - make_interval(hours => u.hours));
    perform pg_temp.tx(u.username, -50, 'prizePool', 'WWW 8', v_now - make_interval(hours => u.hours));
  end loop;
  update public.prize_pools set entries_count = 8 where id = v_pool;

  -- ========== 钱包申请（管理员审核页面） ==========
  insert into public.wallet_requests (user_id, kind, amount, status, note, created_at, processed_at, processed_by)
  values (pg_temp.uid('tanweiming'),  'topUp',  3000, 'pending',  'Bank transfer ref 88231', v_now - interval '2 hours', null, null),
         (pg_temp.uid('hafizrahman'), 'topUp',  1000, 'pending',  'DuitNow ref 50219',       v_now - interval '5 hours', null, null),
         (pg_temp.uid('limmeiling'),  'refund',  800, 'pending',  '',                        v_now - interval '1 day',   null, null),
         (pg_temp.uid('rajeshkumar'), 'topUp',  5000, 'approved', 'Bank transfer ref 77120', v_now - interval '17 days',
          v_now - interval '17 days', (select id from public.profiles where role = 'admin' limit 1)),
         (pg_temp.uid('chongkayan'),  'topUp',  2000, 'rejected', 'Wrong reference number',  v_now - interval '5 days',
          v_now - interval '5 days', (select id from public.profiles where role = 'admin' limit 1));

  -- ========== 代理佣金 ==========
  insert into public.commissions (agent_id, plate_number, amount, status, created_at)
  values (pg_temp.uid('kelvinong'), 'KL 9',    1960, 'paid',    v_now - interval '12 days'),
         (pg_temp.uid('kelvinong'), 'BLU 3',    316, 'paid',    v_now - interval '6 days'),
         (pg_temp.uid('kelvinong'), 'VAA 168',  376, 'pending', v_now - interval '3 days'),
         (pg_temp.uid('farahaziz'), 'KL 168',   350, 'paid',    v_now - interval '8 days'),
         (pg_temp.uid('farahaziz'), 'BMW 1',   1840, 'pending', v_now - interval '2 days');

  -- ========== 通知（示范客户 Tan Wei Ming 与代理 Kelvin Ong） ==========
  insert into public.notifications (user_id, kind, plate, order_number, amount, created_at, is_read, pushed_at)
  select pg_temp.uid(w), k, pl, o, am, v_now - make_interval(mins => m), r, v_now from (values
      ('tanweiming', 'outbid',      'W 8',      null, null,   90, false),
      ('tanweiming', 'newListing',  'BMW 7',    null, null, 1440, false),
      ('tanweiming', 'orderUpdate', null, (select order_number from public.applications
                                           where plate_number = 'VAA 168' and kind = 'buy' limit 1), null, 4000, true),
      ('tanweiming', 'newListing',  'WVV 8888', null, null, 2880, true),
      ('tanweiming', 'walletTopUp', null,       null, 5000, 14400, true),
      ('tanweiming', 'walletTopUp', null,       null, 10000, 41760, true),
      ('kelvinong',  'newListing',  'BMW 7',    null, null, 1440, false),
      ('wongkarhoe', 'orderUpdate', null, (select order_number from public.applications
                                           where plate_number = 'KL 9' and kind = 'buy' limit 1), null, 17280, true),
      ('rajeshkumar','outbid',      'W 8',      null, null, 1200, false),
      ('limmeiling', 'outbid',      'W 8',      null, null, 180, false),
      ('sitihajar',  'outbid',      'VIP 88',   null, null, 120, false)
    ) t(w, k, pl, o, am, m, r);
end $$;

select
  (select count(*) from public.profiles where email like '%@demo.aiconcept.my') as demo_users,
  (select count(*) from demo.records where tbl = 'plates') as plates,
  (select count(*) from demo.records where tbl = 'auctions') as auctions,
  (select count(*) from demo.records where tbl = 'applications') as orders,
  (select count(*) from public.bids b join demo.records r on r.id = b.auction_id) as bids;
