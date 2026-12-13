-- 3. 中标订单被拒绝 → 没收保证金
-- 5. 奖池过了开奖时间 24 小时仍未开奖 → 自动退还参与费（Admin 删除未开奖奖池时也会先退费）
-- 6. 充值被拒、退款批准、退款被拒 → 通知用户
-- 7. 推送改为批量：一次插入多条通知只发起少量请求（每 500 条一批）
-- 8. 最后 2 分钟内出价 → 竞标延长到出价后 2 分钟

-- ========== 新的通知类型 ==========
alter table public.notifications drop constraint notifications_kind_check;
alter table public.notifications add constraint notifications_kind_check check (kind in (
  'auctionEnding', 'outbid', 'orderUpdate', 'prizePool', 'walletTopUp', 'newListing',
  'topUpRejected', 'refundApproved', 'refundRejected', 'prizeRefund', 'depositForfeited'));

-- ========== 3. 没收保证金 ==========
create or replace function public.application_status_changed() returns trigger
language plpgsql security definer set search_path = public as $$
declare v_amount integer; v_forfeited boolean := false; v_note text;
begin
  if new.status = 'completed' and new.invoice_number is null then
    new.invoice_number := public.next_invoice_number();
    new.completed_at := now();
  end if;
  -- 中标订单被拒绝：没收该场竞标冻结的保证金（每张订单只扣一次）
  if new.auction_id is not null and new.user_id is not null
     and new.status = 'rejected' and old.status is distinct from 'rejected' then
    select amount into v_amount from deposit_holds where user_id = new.user_id and auction_id = new.auction_id;
    v_note := 'Deposit forfeited ' || new.order_number;
    if coalesce(v_amount, 0) > 0 and not exists (
         select 1 from wallet_transactions where user_id = new.user_id and purpose = 'deposit' and note = v_note) then
      perform public.record_tx(new.user_id, -v_amount, 'deposit', v_note);
      insert into notifications (user_id, kind, plate, order_number, amount)
      values (new.user_id, 'depositForfeited', new.plate_number, new.order_number, v_amount);
      v_forfeited := true;
    end if;
  end if;
  if new.status is distinct from old.status and new.status in ('contacted', 'approved', 'completed', 'rejected')
     and new.user_id is not null and not v_forfeited then
    insert into notifications (user_id, kind, order_number) values (new.user_id, 'orderUpdate', new.order_number);
  end if;
  return new;
end $$;
revoke execute on function public.application_status_changed() from public, anon, authenticated;

-- ========== 5. 奖池自动退费 ==========
alter table public.prize_pools add column if not exists refunded_at timestamptz;

-- 退还每位参与者的参与费并通知（内部使用）
create or replace function public.refund_prize_entries(p_pool uuid) returns void
language plpgsql security definer set search_path = public as $$
declare pool prize_pools; e prize_entries;
begin
  select * into pool from prize_pools where id = p_pool;
  if pool.id is null or pool.drawn_at is not null or pool.refunded_at is not null then return; end if;
  for e in select * from prize_entries where pool_id = pool.id loop
    if pool.entry_fee > 0 then
      perform public.record_tx(e.user_id, pool.entry_fee, 'prizePool', pool.plate_number || ' refund', 'AIC 0000 0001', null);
    end if;
    insert into notifications (user_id, kind, plate, amount) values (e.user_id, 'prizeRefund', pool.plate_number, pool.entry_fee);
  end loop;
end $$;

-- 过了开奖时间 24 小时仍未开奖的奖池：退费并标记为已取消
create or replace function public.refund_expired_prize_pools() returns void
language plpgsql security definer set search_path = public as $$
declare v_id uuid;
begin
  for v_id in select id from prize_pools
              where drawn_at is null and refunded_at is null and draw_at < now() - interval '24 hours'
              for update skip locked loop
    perform public.refund_prize_entries(v_id);
    update prize_pools set refunded_at = now() where id = v_id;
  end loop;
end $$;

-- Admin 删除还没开奖的奖池：先退费
create or replace function public.prize_pool_before_delete() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  perform public.refund_prize_entries(old.id);
  return old;
end $$;
drop trigger if exists prize_pool_before_delete on public.prize_pools;
create trigger prize_pool_before_delete before delete on public.prize_pools
  for each row execute function public.prize_pool_before_delete();

revoke execute on function public.refund_prize_entries(uuid), public.refund_expired_prize_pools(),
  public.prize_pool_before_delete() from public, anon, authenticated;

select cron.unschedule(jobid) from cron.job where jobname = 'prize-pool-refunds';
select cron.schedule('prize-pool-refunds', '*/10 * * * *', 'select public.refund_expired_prize_pools()');

-- 已退费的奖池不能再参加或开奖
create or replace function public.join_prize_pool(p_pool uuid) returns prize_entries
language plpgsql security definer set search_path = public as $$
declare pool prize_pools; me profiles; e prize_entries; v_code text;
begin
  select * into me from profiles where id = auth.uid();
  if me.id is null then raise exception 'signedOut'; end if;
  if not me.is_active then raise exception 'notAllowed'; end if;
  select * into pool from prize_pools where id = p_pool for update;
  if pool.id is null or pool.refunded_at is not null then raise exception 'closed'; end if;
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

create or replace function public.draw_prize_pool(p_pool uuid) returns prize_entries
language plpgsql security definer set search_path = public as $$
declare pool prize_pools; e prize_entries;
begin
  if not public.is_admin() then raise exception 'notAllowed'; end if;
  select * into pool from prize_pools where id = p_pool for update;
  if pool.id is null or pool.drawn_at is not null or pool.refunded_at is not null then raise exception 'closed'; end if;
  select * into e from prize_entries where pool_id = pool.id order by random() limit 1;
  if e.id is null then raise exception 'noEntries'; end if;
  update prize_pools set winner_entry_id = e.id, winner_user_id = e.user_id, winner_code = e.code,
    drawn_at = now(), winner_order_number = public.next_number('DP') where id = pool.id;
  insert into notifications (user_id, kind, plate)
    select user_id, 'prizePool', pool.plate_number from prize_entries where pool_id = pool.id;
  return e;
end $$;

-- ========== 6. 钱包申请处理结果通知 ==========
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
      insert into notifications (user_id, kind, amount) values (r.user_id, 'refundApproved', r.amount);
    end if;
  else
    insert into notifications (user_id, kind, amount)
    values (r.user_id, case when r.kind = 'topUp' then 'topUpRejected' else 'refundRejected' end, r.amount);
  end if;
  update wallet_requests set status = case when p_approve then 'approved' else 'rejected' end,
    processed_at = now(), processed_by = auth.uid() where id = r.id;
end $$;

-- ========== 8. 最后 2 分钟出价自动延长 ==========
create or replace function public.place_bid(p_auction uuid, p_amount integer) returns void
language plpgsql security definer set search_path = public as $$
declare
  a auctions; me profiles; v_min integer; v_top integer; v_prev uuid;
  c_window constant interval := interval '2 minutes';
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
  if a.deposit > 0 and not exists (select 1 from deposit_holds where user_id = me.id and auction_id = a.id) then
    if public.available_balance(me.id) < a.deposit then raise exception 'insufficientDeposit:%', a.deposit; end if;
    insert into deposit_holds (user_id, auction_id, amount) values (me.id, a.id, a.deposit);
  end if;
  v_prev := public.auction_leader(a.id);
  insert into bids (auction_id, user_id, bidder_name, amount) values (a.id, me.id, me.name, p_amount);
  if a.ends_at - now() < c_window then
    update auctions set ends_at = now() + c_window where id = a.id;
  end if;
  if v_prev is not null and v_prev <> me.id then
    insert into notifications (user_id, kind, plate) values (v_prev, 'outbid', a.plate_number);
  end if;
end $$;

-- ========== 7. 批量推送 ==========
-- 推送函数一次取一批通知：标记已推送，并带上设备与角标数。只给 service_role 用。
create or replace function public.push_payload(p_ids uuid[])
returns table (id uuid, kind text, plate text, order_number text, amount integer,
               token text, language text, badge integer)
language sql volatile security definer set search_path = public as $$
  with claimed as (
    update notifications n set pushed_at = now()
    where n.id = any(p_ids) and n.pushed_at is null
    returning n.id, n.user_id, n.kind, n.plate, n.order_number, n.amount
  ), badges as (
    select x.user_id, count(*)::int as unread
    from notifications x
    where x.user_id in (select user_id from claimed) and not x.is_read
    group by x.user_id
  )
  select c.id, c.kind, c.plate, c.order_number, c.amount, d.token, d.language, coalesce(b.unread, 1)
  from claimed c
  join device_tokens d on d.user_id = c.user_id
  left join badges b on b.user_id = c.user_id
$$;
revoke execute on function public.push_payload(uuid[]) from public, anon, authenticated;
grant execute on function public.push_payload(uuid[]) to service_role;

create or replace function public.push_notifications_batch() returns trigger
language plpgsql security definer set search_path = public as $$
declare v_ids uuid[]; i integer;
begin
  select array_agg(n.id) into v_ids from new_rows n
  where exists (select 1 from device_tokens d where d.user_id = n.user_id);
  if v_ids is null then return null; end if;
  for i in 1 .. array_length(v_ids, 1) by 500 loop
    perform net.http_post(
      url := 'https://iindfuevwdfgnowsjose.supabase.co/functions/v1/push',
      body := jsonb_build_object('ids', to_jsonb(v_ids[i : i + 499])),
      headers := '{"Content-Type": "application/json"}'::jsonb,
      timeout_milliseconds := 60000);
  end loop;
  return null;
end $$;
revoke execute on function public.push_notifications_batch() from public, anon, authenticated;

drop trigger if exists notifications_push on public.notifications;
create trigger notifications_push after insert on public.notifications
  referencing new table as new_rows
  for each statement execute function public.push_notifications_batch();
drop function if exists public.push_notification();
