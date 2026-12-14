-- 示范资料补充：多个奖盘同时进行（先执行 demo_seed.sql）。由 demo_cleanup.sql 一并清除。
do $$
declare v_now timestamptz := now(); v_pool uuid; v_entry uuid; u record;
begin
  if not exists (select 1 from auth.users where email like '%@demo.aiconcept.my') then
    raise exception '请先执行 demo_seed.sql';
  end if;
  if exists (select 1 from prize_pools p join demo.records r on r.id = p.id where p.plate_number in ('VIP 77', 'JHR 88', 'PKR 6')) then
    raise exception '补充奖盘已经存在';
  end if;
  perform set_config('app.system', 'on', true);

  -- 进行中：VIP 77
  insert into prize_pools (plate_number, value, capacity, base_participants, entries_count, draw_at, last_join_at, entry_fee, created_at)
  values ('VIP 77', 36888, 300, 96, 0, v_now + interval '3 days', v_now + interval '2 days 20 hours', 30, v_now - interval '1 day')
  returning id into v_pool;
  insert into demo.records values ('prize_pools', v_pool);
  for u in select * from (values ('ahmadfaizal', 20), ('nurulaisyah', 14), ('wongkarhoe', 6)) t(username, hours) loop
    insert into prize_entries (pool_id, user_id, code, joined_at)
    select v_pool, id, 'AI-' || upper(substr(md5(random()::text), 1, 6)), v_now - make_interval(hours => u.hours)
    from profiles where username = u.username;
    insert into wallet_transactions (user_id, wallet_id, amount, created_at, from_account, to_account,
                                     transaction_number, receipt_number, purpose, note)
    select id, wallet_id, -30, v_now - make_interval(hours => u.hours), wallet_id, 'AIC 0000 0001',
           'TX' || to_char(v_now - make_interval(hours => u.hours), 'YYYYMMDD') || public.random_digits(8),
           'RC' || to_char(v_now - make_interval(hours => u.hours), 'YYYYMMDD') || public.random_digits(6), 'prizePool', 'VIP 77'
    from profiles where username = u.username;
  end loop;
  update prize_pools set entries_count = 3 where id = v_pool;

  -- 待开奖：JHR 88（已截止参加，6 小时后开奖）
  insert into prize_pools (plate_number, value, capacity, base_participants, entries_count, draw_at, last_join_at, entry_fee, created_at)
  values ('JHR 88', 22000, 200, 196, 0, v_now + interval '6 hours', v_now - interval '2 hours', 20, v_now - interval '6 days')
  returning id into v_pool;
  insert into demo.records values ('prize_pools', v_pool);
  for u in select * from (values ('tanweiming', 100), ('rajeshkumar', 80)) t(username, hours) loop
    insert into prize_entries (pool_id, user_id, code, joined_at)
    select v_pool, id, 'AI-' || upper(substr(md5(random()::text), 1, 6)), v_now - make_interval(hours => u.hours)
    from profiles where username = u.username;
    insert into wallet_transactions (user_id, wallet_id, amount, created_at, from_account, to_account,
                                     transaction_number, receipt_number, purpose, note)
    select id, wallet_id, -20, v_now - make_interval(hours => u.hours), wallet_id, 'AIC 0000 0001',
           'TX' || to_char(v_now - make_interval(hours => u.hours), 'YYYYMMDD') || public.random_digits(8),
           'RC' || to_char(v_now - make_interval(hours => u.hours), 'YYYYMMDD') || public.random_digits(6), 'prizePool', 'JHR 88'
    from profiles where username = u.username;
  end loop;
  update prize_pools set entries_count = 2 where id = v_pool;

  -- 已开奖：PKR 6（3 天前开奖，Lim Mei Ling 中奖）
  insert into prize_pools (plate_number, value, capacity, base_participants, entries_count, draw_at, last_join_at, entry_fee, created_at)
  values ('PKR 6', 18000, 200, 198, 0, v_now - interval '3 days', v_now - interval '3 days 2 hours', 20, v_now - interval '12 days')
  returning id into v_pool;
  insert into demo.records values ('prize_pools', v_pool);
  insert into prize_entries (pool_id, user_id, code, joined_at)
  select v_pool, id, 'AI-' || upper(substr(md5(random()::text), 1, 6)), v_now - interval '9 days'
  from profiles where username in ('limmeiling', 'leejunhao');
  select e.id into v_entry from prize_entries e join profiles p on p.id = e.user_id
  where e.pool_id = v_pool and p.username = 'limmeiling';
  update prize_pools p set entries_count = 2, winner_entry_id = e.id, winner_user_id = e.user_id, winner_code = e.code,
    drawn_at = v_now - interval '3 days',
    winner_order_number = 'DP-' || to_char(v_now - interval '3 days', 'YYYYMMDD') || '-0901'
  from prize_entries e where p.id = v_pool and e.id = v_entry;
end $$;
