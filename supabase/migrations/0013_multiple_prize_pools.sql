-- 奖盘改为可同时进行多个（像竞标页面一样的列表）
-- 1. app_snapshot 新增 pools（多个奖盘）与 prize_entries（这些奖盘的参与记录）；
--    旧的 pool / pool_entries 保留给旧版 App。
-- 2. 奖盘新增 / 修改 / 有人参加 / 开奖 / 删除时广播到频道 "auctions"（事件 "pool"），
--    App 只更新参加人数，不必整页刷新。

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
    'pool', case when v_pool.id is null then null else to_jsonb(v_pool) end,
    -- 多个奖盘：所有未结束的，加上最近 30 个已开奖 / 已退费的
    'pools', coalesce((select jsonb_agg(to_jsonb(p) order by p.draw_at) from (
               select * from prize_pools where drawn_at is null and refunded_at is null
               union all
               (select * from prize_pools where drawn_at is not null or refunded_at is not null
                order by coalesce(drawn_at, refunded_at) desc limit 30)) p), '[]'::jsonb));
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
      -- 上面列出的所有奖盘的参与记录（RLS：客户只看到自己的，管理员看到全部）
      'prize_entries', coalesce((select jsonb_agg(to_jsonb(e) order by e.joined_at desc)
                                 from prize_entries e
                                 where e.pool_id in (select id from prize_pools where drawn_at is null and refunded_at is null
                                                     union all
                                                     (select id from prize_pools where drawn_at is not null or refunded_at is not null
                                                      order by coalesce(drawn_at, refunded_at) desc limit 30))), '[]'::jsonb),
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

create or replace function public.prize_pools_broadcast() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  perform realtime.send(
    jsonb_build_object('pool_id', coalesce(new.id, old.id), 'op', tg_op,
                       'entries_count', new.entries_count, 'drawn_at', new.drawn_at, 'refunded_at', new.refunded_at),
    'pool', 'auctions', false);
  return null;
end $$;
revoke execute on function public.prize_pools_broadcast() from public, anon, authenticated;
drop trigger if exists prize_pools_broadcast on public.prize_pools;
create trigger prize_pools_broadcast after insert or update or delete on public.prize_pools
  for each row execute function public.prize_pools_broadcast();
