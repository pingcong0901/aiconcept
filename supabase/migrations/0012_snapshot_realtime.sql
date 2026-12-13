-- 竞标实时更新 + 减轻刷新负担
-- 1. app_snapshot：App 每次刷新只发 1 个请求；分"公开 / 个人"两部分，各带一个指纹（md5），
--    没变的部分不再下载。
-- 2. 出价、竞标变动时通过 Realtime 广播到频道 "auctions"，App 1 秒内更新。

-- ========== 1. 一次取回 App 需要的资料（按 RLS 只返回本人可见的） ==========
create or replace function public.app_snapshot(p_public_hash text default null, p_private_hash text default null)
returns jsonb language plpgsql stable security invoker set search_path = public as $$
declare
  v_public jsonb; v_private jsonb; v_pool prize_pools; v_uid uuid := auth.uid();
  v_public_hash text; v_private_hash text;
begin
  select * into v_pool from prize_pools order by created_at desc limit 1;

  v_public := jsonb_build_object(
    'plates', coalesce((select jsonb_agg(to_jsonb(p) order by p.listed_at desc) from plates p), '[]'::jsonb),
    -- 每场竞标只带最高的 10 笔出价和总出价数；完整记录在打开竞标页时另外读取
    'auctions', coalesce((
      select jsonb_agg(to_jsonb(a) || jsonb_build_object(
               'bid_count', (select count(*) from bids b where b.auction_id = a.id),
               'bids', coalesce((select jsonb_agg(to_jsonb(t)) from (
                          select b.id, b.user_id, b.bidder_name, b.amount, b.placed_at from bids b
                          where b.auction_id = a.id order by b.amount desc, b.placed_at asc limit 10) t), '[]'::jsonb))
             order by a.starts_at desc)
      from auctions a), '[]'::jsonb),
    'pool', case when v_pool.id is null then null else to_jsonb(v_pool) end);
  v_public_hash := md5(v_public::text);

  if v_uid is not null then
    v_private := jsonb_build_object(
      'profiles', coalesce((select jsonb_agg(to_jsonb(p) order by p.joined_at desc) from profiles p), '[]'::jsonb),
      'applications', coalesce((
        select jsonb_agg(to_jsonb(a) || jsonb_build_object('attachments',
                 coalesce((select jsonb_agg(to_jsonb(t)) from attachments t where t.application_id = a.id), '[]'::jsonb))
               order by a.created_at desc)
        from applications a), '[]'::jsonb),
      'holds', coalesce((select jsonb_agg(to_jsonb(h)) from deposit_holds h), '[]'::jsonb),
      'transactions', coalesce((select jsonb_agg(to_jsonb(t) order by t.created_at desc) from wallet_transactions t), '[]'::jsonb),
      'notifications', coalesce((select jsonb_agg(to_jsonb(n) order by n.created_at desc) from (
                         select * from notifications order by created_at desc limit 100) n), '[]'::jsonb),
      'commissions', coalesce((select jsonb_agg(to_jsonb(c) order by c.created_at desc) from commissions c), '[]'::jsonb),
      'consents', coalesce((select jsonb_agg(to_jsonb(c)) from consents c where c.user_id = v_uid), '[]'::jsonb),
      'invites', coalesce((select jsonb_agg(to_jsonb(i)) from invite_codes i), '[]'::jsonb),
      'wallet_requests', coalesce((select jsonb_agg(to_jsonb(r) order by r.created_at desc) from wallet_requests r), '[]'::jsonb),
      'pool_entries', coalesce((select jsonb_agg(to_jsonb(e) order by e.joined_at desc)
                                from prize_entries e where e.pool_id = v_pool.id), '[]'::jsonb),
      'my_bids', coalesce((select jsonb_agg(to_jsonb(t)) from (
                   select b.id, b.auction_id, b.user_id, b.bidder_name, b.amount, b.placed_at
                   from bids b where b.user_id = v_uid) t), '[]'::jsonb));
    v_private_hash := md5(v_private::text);
  end if;

  return jsonb_build_object(
    'signed_in', v_uid is not null,
    'public_hash', v_public_hash,
    'private_hash', v_private_hash,
    'public', case when p_public_hash is distinct from v_public_hash then v_public end,
    'private', case when v_private is not null and p_private_hash is distinct from v_private_hash then v_private end);
end $$;
grant execute on function public.app_snapshot(text, text) to anon, authenticated;

-- ========== 2. Realtime 广播 ==========
-- 出价：把新出价、总出价数、（可能已延长的）结束时间广播到频道 "auctions"
create or replace function public.place_bid(p_auction uuid, p_amount integer) returns void
language plpgsql security definer set search_path = public as $$
declare
  a auctions; me profiles; v_min integer; v_top integer; v_prev uuid; v_bid bids;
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
  insert into bids (auction_id, user_id, bidder_name, amount) values (a.id, me.id, me.name, p_amount) returning * into v_bid;
  if a.ends_at - now() < c_window then
    a.ends_at := now() + c_window;
    update auctions set ends_at = a.ends_at where id = a.id;
  end if;
  if v_prev is not null and v_prev <> me.id then
    insert into notifications (user_id, kind, plate) values (v_prev, 'outbid', a.plate_number);
  end if;
  perform realtime.send(
    jsonb_build_object('auction_id', a.id, 'ends_at', a.ends_at,
                       'bid_count', (select count(*) from bids where auction_id = a.id),
                       'bid', jsonb_build_object('id', v_bid.id, 'user_id', v_bid.user_id, 'bidder_name', v_bid.bidder_name,
                                                 'amount', v_bid.amount, 'placed_at', v_bid.placed_at)),
    'bid', 'auctions', false);
end $$;

-- 竞标被新增 / 修改 / 结束 / 删除：通知正在看的 App 更新
create or replace function public.auctions_broadcast() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  perform realtime.send(
    jsonb_build_object('auction_id', coalesce(new.id, old.id), 'op', tg_op,
                       'ends_at', new.ends_at, 'closed_manually', new.closed_manually),
    'auction', 'auctions', false);
  return null;
end $$;
revoke execute on function public.auctions_broadcast() from public, anon, authenticated;
drop trigger if exists auctions_broadcast on public.auctions;
create trigger auctions_broadcast after insert or delete or update of starts_at, ends_at, closed_manually,
  starting_price, increment, deposit, plate_number on public.auctions
  for each row execute function public.auctions_broadcast();
