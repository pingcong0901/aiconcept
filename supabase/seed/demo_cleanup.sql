-- 一键清除 demo_seed.sql 建立的示范资料（只删示范帐号和 demo.records 里记录的资料，不动正式资料）。
do $$
declare v_users uuid[]; v_auctions uuid[]; v_pools uuid[];
begin
  perform set_config('app.system', 'on', true);
  select array_agg(id) into v_users from auth.users where email like '%@demo.aiconcept.my';
  select array_agg(id) into v_auctions from demo.records where tbl = 'auctions';
  select array_agg(id) into v_pools from demo.records where tbl = 'prize_pools';

  -- 竞标与奖池（先删参与记录再删奖池，避免删除时触发自动退费）
  delete from public.deposit_holds where auction_id = any(v_auctions) or user_id = any(v_users);
  delete from public.bids where auction_id = any(v_auctions) or user_id = any(v_users);
  delete from public.prize_entries where pool_id = any(v_pools) or user_id = any(v_users);
  alter table public.prize_pools disable trigger prize_pool_before_delete;
  delete from public.prize_pools where id = any(v_pools);
  alter table public.prize_pools enable trigger prize_pool_before_delete;

  -- 订单、钱包、佣金、通知
  delete from public.applications where id in (select id from demo.records where tbl = 'applications')
                                     or user_id = any(v_users) or auction_id = any(v_auctions);
  delete from public.auctions where id = any(v_auctions);
  delete from public.plates where id in (select id from demo.records where tbl = 'plates');
  delete from public.wallet_transactions where user_id = any(v_users);
  delete from public.wallet_requests where user_id = any(v_users);
  delete from public.commissions where agent_id = any(v_users);
  delete from public.notifications where user_id = any(v_users);
  delete from public.consents where user_id = any(v_users);

  -- 帐号（profiles 随 auth.users 级联删除）
  delete from auth.identities where user_id = any(v_users);
  delete from auth.users where id = any(v_users);
  truncate demo.records;
end $$;
