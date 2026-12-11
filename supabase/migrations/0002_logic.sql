-- AIConcept 服务器端业务规则：注册、订单号、竞标、保证金、奖盘、钱包、通知

-- ========== 通用 ==========
create or replace function public.my_day() returns text
language sql stable as $$ select to_char(now() at time zone 'Asia/Kuala_Lumpur', 'YYYYMMDD') $$;

-- 流水号：PREFIX-yyyyMMdd-0001（每个前缀每天重新编号）
create or replace function public.next_number(p_prefix text) returns text
language plpgsql security definer set search_path = public as $$
declare v_key text := p_prefix || '-' || public.my_day(); v integer;
begin
  insert into counters (key, value) values (v_key, 1)
  on conflict (key) do update set value = counters.value + 1
  returning value into v;
  return v_key || '-' || lpad(v::text, 4, '0');
end $$;

-- 发票号：INV-yyyy-0001（每年重新编号）
create or replace function public.next_invoice_number() returns text
language plpgsql security definer set search_path = public as $$
declare v_key text := 'INV-' || to_char(now() at time zone 'Asia/Kuala_Lumpur', 'YYYY'); v integer;
begin
  insert into counters (key, value) values (v_key, 1)
  on conflict (key) do update set value = counters.value + 1
  returning value into v;
  return v_key || '-' || lpad(v::text, 4, '0');
end $$;

create or replace function public.random_digits(n integer) returns text
language sql volatile as $$
  select string_agg(floor(random() * 10)::int::text, '') from generate_series(1, n)
$$;

create or replace function public.is_system() returns boolean
language sql stable as $$ select coalesce(current_setting('app.system', true), '') = 'on' $$;

-- ========== 钱包余额 / 冻结 ==========
create or replace function public.wallet_balance(p_user uuid) returns integer
language sql stable security definer set search_path = public as $$
  select coalesce(sum(amount), 0)::int from wallet_transactions where user_id = p_user
$$;

create or replace function public.auction_leader(p_auction uuid) returns uuid
language sql stable security definer set search_path = public as $$
  select user_id from bids where auction_id = p_auction order by amount desc, placed_at asc limit 1
$$;

-- 冻结中的保证金：竞标未结束；或已中标且中标订单未完成
create or replace function public.frozen_amount(p_user uuid) returns integer
language sql stable security definer set search_path = public as $$
  select coalesce(sum(h.amount), 0)::int
  from deposit_holds h join auctions a on a.id = h.auction_id
  where h.user_id = p_user and (
    not (a.closed_manually or now() >= a.ends_at)
    or (public.auction_leader(a.id) = p_user
        and coalesce((select status from applications where auction_id = a.id limit 1), '') <> 'completed'))
$$;

create or replace function public.available_balance(p_user uuid) returns integer
language sql stable security definer set search_path = public as $$
  select public.wallet_balance(p_user) - public.frozen_amount(p_user)
$$;

-- 记一笔流水（内部使用）
create or replace function public.record_tx(p_user uuid, p_amount integer, p_purpose text, p_note text,
                                            p_from text default null, p_to text default null)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_wallet text; v_id uuid;
begin
  select wallet_id into v_wallet from profiles where id = p_user;
  insert into wallet_transactions (user_id, wallet_id, amount, from_account, to_account,
                                   transaction_number, receipt_number, purpose, note)
  values (p_user, v_wallet, p_amount,
          coalesce(p_from, case when p_amount >= 0 then 'FPX' else v_wallet end),
          coalesce(p_to, case when p_amount >= 0 then v_wallet else 'AIC 0000 0001' end),
          'TX' || public.my_day() || public.random_digits(8),
          'RC' || public.my_day() || public.random_digits(6),
          p_purpose, coalesce(p_note, ''))
  returning id into v_id;
  return v_id;
end $$;
revoke execute on function public.record_tx from public, anon, authenticated;

-- ========== 注册 ==========
create or replace function public.make_wallet_id() returns text
language plpgsql volatile set search_path = public as $$
declare v text;
begin
  loop
    v := 'AIC ' || lpad(floor(random() * 10000)::int::text, 4, '0') || ' ' || lpad(floor(random() * 10000)::int::text, 4, '0');
    exit when not exists (select 1 from profiles where wallet_id = v) and v <> 'AIC 0000 0001';
  end loop;
  return v;
end $$;

create or replace function public.next_agent_code() returns text
language sql volatile security definer set search_path = public as $$
  select 'AC' || lpad((coalesce(max(substring(agent_code from 3)::int), 0) + 1)::text, 3, '0')
  from profiles where agent_code ~ '^AC[0-9]+$'
$$;

-- 注册前检查（未登录可调用）：返回 ok 或错误代码
create or replace function public.check_registration(p_username text, p_email text, p_invite_code text)
returns text language plpgsql stable security definer set search_path = public as $$
declare v_code text := upper(trim(coalesce(p_invite_code, '')));
begin
  if p_username !~ '^[A-Za-z0-9_]{3,20}$' then return 'invalidUsername'; end if;
  if exists (select 1 from profiles where lower(username) = lower(p_username)) then return 'usernameTaken'; end if;
  if exists (select 1 from auth.users where lower(email) = lower(trim(p_email))) then return 'emailTaken'; end if;
  if exists (select 1 from admin_emails where lower(email) = lower(trim(p_email))) then return 'ok'; end if;
  if exists (select 1 from invite_codes where upper(code) = v_code)
     or exists (select 1 from profiles where upper(agent_code) = v_code and role = 'agent' and is_active) then
    return 'ok';
  end if;
  return 'invalidInviteCode';
end $$;
grant execute on function public.check_registration to anon, authenticated;

-- 是否为代理邀请码（注册页据此加显示中介规则勾选）
create or replace function public.is_agent_invite_code(p_code text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from invite_codes where kind = 'agent' and upper(code) = upper(trim(coalesce(p_code, ''))))
$$;
grant execute on function public.is_agent_invite_code to anon, authenticated;

-- 新用户：按邀请码决定角色，建立资料与钱包
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  meta jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb);
  v_username text := trim(coalesce(meta->>'username', ''));
  v_code text := upper(trim(coalesce(meta->>'invite_code', '')));
  v_role text;
  v_agent_code text;
begin
  if exists (select 1 from admin_emails where lower(email) = lower(new.email)) then
    v_role := 'admin';
  elsif exists (select 1 from invite_codes where upper(code) = v_code and kind = 'agent') then
    v_role := 'agent';
  elsif exists (select 1 from invite_codes where upper(code) = v_code and kind = 'customer')
     or exists (select 1 from profiles where upper(agent_code) = v_code and role = 'agent') then
    v_role := 'customer';
  else
    raise exception 'invalidInviteCode';
  end if;
  if v_username = '' then v_username := split_part(new.email, '@', 1); end if;
  if v_role = 'agent' then v_agent_code := public.next_agent_code(); end if;

  insert into profiles (id, username, name, phone, phone_country, email, role, agent_code, referrer_code, wallet_id)
  values (new.id, v_username, v_username, coalesce(meta->>'phone', ''),
          case when meta->>'phone_country' = 'singapore' then 'singapore' else 'malaysia' end,
          lower(new.email), v_role, v_agent_code, nullif(v_code, ''), public.make_wallet_id());

  -- 第一个 Admin 接管平台的两个邀请码
  if v_role = 'admin' then
    update invite_codes set owner_id = new.id where owner_id is null;
  end if;
  return new;
end $$;

create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- 非 Admin 不能改自己的角色、代理码、钱包等
create or replace function public.guard_profile_update() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if public.is_system() or public.is_admin() then return new; end if;
  new.role := old.role;
  new.agent_code := old.agent_code;
  new.referrer_code := old.referrer_code;
  new.is_active := old.is_active;
  new.wallet_id := old.wallet_id;
  new.username := old.username;
  new.joined_at := old.joined_at;
  return new;
end $$;
create trigger guard_profile_update before update on public.profiles
  for each row execute function public.guard_profile_update();

-- Admin：改角色（成为代理时自动发代理码）
create or replace function public.admin_set_role(p_user uuid, p_role text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'notAllowed'; end if;
  update profiles set role = p_role,
    agent_code = case when p_role = 'agent' and agent_code is null then public.next_agent_code() else agent_code end
  where id = p_user;
end $$;

-- ========== 订单 ==========
create or replace function public.prepare_application() returns trigger
language plpgsql security definer set search_path = public as $$
declare v_prefix text; me profiles;
begin
  if not public.is_system() then
    select * into me from profiles where id = auth.uid();
    new.user_id := auth.uid();
    new.status := 'pending';
    new.auction_id := null;
    new.invoice_number := null;
    new.completed_at := null;
    new.created_at := now();
    if coalesce(new.referrer_code, '') = '' then
      new.referrer_code := coalesce(me.agent_code, me.referrer_code, '');
    end if;
  end if;
  if new.order_number is null then
    v_prefix := case new.kind when 'sell' then 'SL' when 'consign' then 'SS' when 'keep' then 'MT'
                              when 'buy' then case when new.auction_id is null then 'BY' else 'WB' end else 'AG' end;
    new.order_number := public.next_number(v_prefix);
  end if;
  return new;
end $$;
create trigger prepare_application before insert on public.applications
  for each row execute function public.prepare_application();

-- 完成时发发票号；状态变化通知客户
create or replace function public.application_status_changed() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.status = 'completed' and new.invoice_number is null then
    new.invoice_number := public.next_invoice_number();
    new.completed_at := now();
  end if;
  if new.status is distinct from old.status and new.status in ('contacted', 'approved', 'completed')
     and new.user_id is not null then
    insert into notifications (user_id, kind, order_number) values (new.user_id, 'orderUpdate', new.order_number);
  end if;
  return new;
end $$;
create trigger application_status_changed before update on public.applications
  for each row execute function public.application_status_changed();

-- Admin：已批准的代理申请 → 把申请人升级为代理
create or replace function public.promote_applicant_to_agent(p_application uuid) returns text
language plpgsql security definer set search_path = public as $$
declare v_user uuid; v_code text;
begin
  if not public.is_admin() then raise exception 'notAllowed'; end if;
  select user_id into v_user from applications where id = p_application;
  if v_user is null then raise exception 'noApplicantAccount'; end if;
  perform set_config('app.system', 'on', true);
  update profiles set role = 'agent', agent_code = coalesce(agent_code, public.next_agent_code())
  where id = v_user returning agent_code into v_code;
  update applications set status = 'completed' where id = p_application;
  return v_code;
end $$;

-- ========== 竞标 ==========
create or replace function public.place_bid(p_auction uuid, p_amount integer) returns void
language plpgsql security definer set search_path = public as $$
declare
  a auctions; me profiles; v_min integer; v_top integer; v_prev uuid;
begin
  select * into me from profiles where id = auth.uid();
  if me.id is null then raise exception 'signedOut'; end if;
  if me.role = 'admin' or not me.is_active then raise exception 'notAllowed'; end if;
  select * into a from auctions where id = p_auction for update;
  if a.id is null or a.closed_manually or now() < a.starts_at or now() >= a.ends_at then
    raise exception 'notLive';
  end if;
  select max(amount) into v_top from bids where auction_id = a.id;
  v_min := case when v_top is null then a.starting_price else v_top + a.increment end;
  if p_amount < v_min then raise exception 'tooLow:%', v_min; end if;
  -- 第一次出价冻结保证金
  if a.deposit > 0 and not exists (select 1 from deposit_holds where user_id = me.id and auction_id = a.id) then
    if public.available_balance(me.id) < a.deposit then raise exception 'insufficientDeposit:%', a.deposit; end if;
    insert into deposit_holds (user_id, auction_id, amount) values (me.id, a.id, a.deposit);
  end if;
  v_prev := public.auction_leader(a.id);
  insert into bids (auction_id, user_id, bidder_name, amount) values (a.id, me.id, me.name, p_amount);
  if v_prev is not null and v_prev <> me.id then
    insert into notifications (user_id, kind, plate) values (v_prev, 'outbid', a.plate_number);
  end if;
end $$;

-- 结束的竞标：为最高出价者建立 WB 中标订单（可重复调用）
create or replace function public.finalize_auctions() returns void
language plpgsql security definer set search_path = public as $$
declare a auctions; b bids; p profiles;
begin
  perform set_config('app.system', 'on', true);
  for a in select * from auctions
           where (closed_manually or now() >= ends_at)
             and not exists (select 1 from applications where auction_id = auctions.id) loop
    select * into b from bids where auction_id = a.id order by amount desc, placed_at asc limit 1;
    continue when b.id is null or b.user_id is null;
    select * into p from profiles where id = b.user_id;
    insert into applications (kind, status, plate_number, name, phone, email, amount, remark,
                              referrer_code, user_id, created_at, auction_id)
    values ('buy', 'pending', a.plate_number, p.name,
            case p.phone_country when 'singapore' then '+65 ' else '+60 ' end || regexp_replace(p.phone, '^0', ''),
            p.email, b.amount, 'Auction win', coalesce(p.referrer_code, ''), p.id, least(a.ends_at, now()), a.id);
  end loop;
end $$;

-- Admin：立即结束竞标
create or replace function public.close_auction(p_auction uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'notAllowed'; end if;
  update auctions set closed_manually = true, ends_at = least(ends_at, now()) where id = p_auction;
  perform public.finalize_auctions();
end $$;

-- ========== 奖盘 ==========
create or replace function public.join_prize_pool(p_pool uuid) returns prize_entries
language plpgsql security definer set search_path = public as $$
declare pool prize_pools; me profiles; e prize_entries; v_code text;
begin
  select * into me from profiles where id = auth.uid();
  if me.id is null then raise exception 'signedOut'; end if;
  select * into pool from prize_pools where id = p_pool for update;
  if pool.id is null then raise exception 'closed'; end if;
  select * into e from prize_entries where pool_id = pool.id and user_id = me.id;
  if e.id is not null then return e; end if;
  if pool.drawn_at is not null or now() >= pool.draw_at or now() >= pool.last_join_at then raise exception 'closed'; end if;
  if pool.base_participants + pool.entries_count >= pool.capacity then raise exception 'full'; end if;
  if public.available_balance(me.id) < pool.entry_fee then raise exception 'insufficientBalance:%', pool.entry_fee; end if;
  if pool.entry_fee > 0 then
    perform public.record_tx(me.id, -pool.entry_fee, 'prizePool', pool.plate_number);
  end if;
  loop
    v_code := 'AI-' || (select string_agg(substr('ABCDEFGHJKLMNPQRSTUVWXYZ23456789', floor(random() * 32)::int + 1, 1), '')
                        from generate_series(1, 6));
    exit when not exists (select 1 from prize_entries where code = v_code);
  end loop;
  insert into prize_entries (pool_id, user_id, code) values (pool.id, me.id, v_code) returning * into e;
  update prize_pools set entries_count = entries_count + 1 where id = pool.id;
  return e;
end $$;

-- Admin：随机抽出得奖者，发 DP 订单号
create or replace function public.draw_prize_pool(p_pool uuid) returns prize_entries
language plpgsql security definer set search_path = public as $$
declare pool prize_pools; e prize_entries;
begin
  if not public.is_admin() then raise exception 'notAllowed'; end if;
  select * into pool from prize_pools where id = p_pool for update;
  if pool.id is null or pool.drawn_at is not null then raise exception 'closed'; end if;
  select * into e from prize_entries where pool_id = pool.id order by random() limit 1;
  if e.id is null then raise exception 'noEntries'; end if;
  update prize_pools set winner_entry_id = e.id, winner_user_id = e.user_id, winner_code = e.code,
    drawn_at = now(), winner_order_number = public.next_number('DP') where id = pool.id;
  insert into notifications (user_id, kind, plate)
    select user_id, 'prizePool', pool.plate_number from prize_entries where pool_id = pool.id;
  return e;
end $$;

-- ========== 钱包：申请与 Admin 处理 ==========
create or replace function public.request_wallet(p_kind text, p_amount integer, p_note text default '')
returns wallet_requests language plpgsql security definer set search_path = public as $$
declare r wallet_requests;
begin
  if auth.uid() is null then raise exception 'signedOut'; end if;
  if p_amount <= 0 or p_kind not in ('topUp', 'refund') then raise exception 'invalidAmount'; end if;
  if p_kind = 'refund' and public.available_balance(auth.uid()) < p_amount then raise exception 'insufficientBalance'; end if;
  insert into wallet_requests (user_id, kind, amount, note) values (auth.uid(), p_kind, p_amount, coalesce(p_note, ''))
  returning * into r;
  return r;
end $$;

create or replace function public.process_wallet_request(p_request uuid, p_approve boolean) returns void
language plpgsql security definer set search_path = public as $$
declare r wallet_requests;
begin
  if not public.is_admin() then raise exception 'notAllowed'; end if;
  select * into r from wallet_requests where id = p_request for update;
  if r.id is null or r.status <> 'pending' then raise exception 'alreadyProcessed'; end if;
  if p_approve then
    if r.kind = 'topUp' then
      perform public.record_tx(r.user_id, r.amount, 'topUp', 'Manual credit');
      insert into notifications (user_id, kind, amount) values (r.user_id, 'walletTopUp', r.amount);
    else
      if public.available_balance(r.user_id) < r.amount then raise exception 'insufficientBalance'; end if;
      perform public.record_tx(r.user_id, -r.amount, 'refund', '', null, 'Bank');
    end if;
  end if;
  update wallet_requests set status = case when p_approve then 'approved' else 'rejected' end,
    processed_at = now(), processed_by = auth.uid() where id = r.id;
end $$;

-- 只开放给登录用户的函数
revoke execute on function public.place_bid, public.finalize_auctions, public.close_auction,
  public.join_prize_pool, public.draw_prize_pool, public.request_wallet, public.process_wallet_request,
  public.admin_set_role, public.promote_applicant_to_agent, public.wallet_balance, public.frozen_amount,
  public.available_balance, public.next_number, public.next_invoice_number
  from public, anon;
grant execute on function public.place_bid, public.finalize_auctions, public.close_auction,
  public.join_prize_pool, public.draw_prize_pool, public.request_wallet, public.process_wallet_request,
  public.admin_set_role, public.promote_applicant_to_agent
  to authenticated;
-- 内部函数：只能在服务器端函数里使用（避免查看他人余额）
revoke execute on function public.wallet_balance, public.frozen_amount, public.available_balance,
  public.next_number, public.next_invoice_number, public.make_wallet_id, public.next_agent_code,
  public.auction_leader, public.handle_new_user, public.guard_profile_update, public.prepare_application,
  public.application_status_changed
  from public, anon, authenticated;
