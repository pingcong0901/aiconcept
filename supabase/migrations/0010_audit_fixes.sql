-- 前后端检查后的修复（2026-12-13）

-- 1. 代理编号改用计数器，永不重复使用
--    （原来取"最大编号 + 1"，最大编号的代理注销后，新代理会拿到同一个编号，
--     并因此看到前一个代理推荐的客户资料。）
insert into public.counters (key, value)
select 'AGENT', coalesce(max(substring(agent_code from 3)::int), 0)
from public.profiles where agent_code ~ '^AC[0-9]+$'
on conflict (key) do update set value = greatest(counters.value, excluded.value);

create or replace function public.next_agent_code() returns text
language plpgsql volatile security definer set search_path = public as $$
declare v integer;
begin
  insert into counters (key, value) values ('AGENT', 1)
  on conflict (key) do update set value = counters.value + 1
  returning value into v;
  return 'AC' || lpad(v::text, 3, '0');
end $$;
revoke execute on function public.next_agent_code() from public, anon, authenticated;

-- 2. 中标订单被拒绝时释放保证金（原来会永久冻结）
create or replace function public.frozen_amount(p_user uuid) returns integer
language sql stable security definer set search_path = public as $$
  select coalesce(sum(h.amount), 0)::int
  from deposit_holds h join auctions a on a.id = h.auction_id
  where h.user_id = p_user and (
    not (a.closed_manually or now() >= a.ends_at)
    or (public.auction_leader(a.id) = p_user
        and coalesce((select status from applications where auction_id = a.id limit 1), '')
            not in ('completed', 'rejected')))
$$;
revoke execute on function public.frozen_amount(uuid) from public, anon, authenticated;

-- 3. 提交申请：不接受客户自带订单号；停用帐号不能提交
create or replace function public.prepare_application() returns trigger
language plpgsql security definer set search_path = public as $$
declare v_prefix text; me profiles;
begin
  if not public.is_system() then
    select * into me from profiles where id = auth.uid();
    if me.id is null or not me.is_active then raise exception 'notAllowed'; end if;
    new.user_id := auth.uid();
    new.status := 'pending';
    new.auction_id := null;
    new.invoice_number := null;
    new.completed_at := null;
    new.order_number := null;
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
revoke execute on function public.prepare_application() from public, anon, authenticated;

-- 4. 停用帐号不能参加奖池、不能申请充值/退款
create or replace function public.join_prize_pool(p_pool uuid) returns prize_entries
language plpgsql security definer set search_path = public as $$
declare pool prize_pools; me profiles; e prize_entries; v_code text;
begin
  select * into me from profiles where id = auth.uid();
  if me.id is null then raise exception 'signedOut'; end if;
  if not me.is_active then raise exception 'notAllowed'; end if;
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

create or replace function public.request_wallet(p_kind text, p_amount integer, p_note text default '')
returns wallet_requests language plpgsql security definer set search_path = public as $$
declare r wallet_requests;
begin
  if auth.uid() is null then raise exception 'signedOut'; end if;
  if not exists (select 1 from profiles where id = auth.uid() and is_active) then raise exception 'notAllowed'; end if;
  if p_amount <= 0 or p_kind not in ('topUp', 'refund') then raise exception 'invalidAmount'; end if;
  if p_kind = 'refund' and public.available_balance(auth.uid()) < p_amount then raise exception 'insufficientBalance'; end if;
  insert into wallet_requests (user_id, kind, amount, note) values (auth.uid(), p_kind, p_amount, coalesce(p_note, ''))
  returning * into r;
  return r;
end $$;

-- 5. 资料里的邮箱只能由 Admin 改（登录邮箱在 Auth，只改资料会和登录邮箱不一致）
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
  new.email := old.email;
  return new;
end $$;
revoke execute on function public.guard_profile_update() from public, anon, authenticated;

-- 6. 注销帐号后保留钱包流水（会计记录需保存），只解除与用户的关联；
--    代理有待付佣金时不能注销
alter table public.wallet_transactions alter column user_id drop not null;
alter table public.wallet_transactions drop constraint wallet_transactions_user_id_fkey,
  add constraint wallet_transactions_user_id_fkey foreign key (user_id) references public.profiles(id) on delete set null;

create or replace function public.delete_my_account() returns void
language plpgsql security definer set search_path = public as $$
declare me profiles;
begin
  select * into me from profiles where id = auth.uid();
  if me.id is null then raise exception 'signedOut'; end if;
  if me.role = 'admin' then raise exception 'adminAccount'; end if;
  if public.wallet_balance(me.id) <> 0 or public.frozen_amount(me.id) > 0 then raise exception 'hasBalance'; end if;
  if exists (select 1 from wallet_requests where user_id = me.id and status = 'pending') then
    raise exception 'pendingRequests';
  end if;
  if exists (select 1 from applications where user_id = me.id and status in ('pending', 'contacted', 'approved')) then
    raise exception 'openOrders';
  end if;
  if exists (select 1 from commissions where agent_id = me.id and status = 'pending') then
    raise exception 'pendingCommissions';
  end if;
  delete from auth.users where id = me.id;
end $$;
revoke execute on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;
