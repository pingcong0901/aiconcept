-- ========== 1. App 内删除帐号 ==========
-- 有余额、冻结保证金、处理中的钱包申请或未完成订单时不能删除；Admin 帐号不能自行删除。
-- 订单与附件作为业务记录保留（user_id 变为空），其余个人资料随帐号删除。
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
  delete from auth.users where id = me.id;
end $$;
revoke execute on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;

-- ========== 5. 竞标即将结束 / 新车牌上架 通知 ==========
alter table public.auctions add column if not exists ending_notified boolean not null default false;

-- 结束前 1 小时内通知出过价的人（每场一次）
create or replace function public.notify_auctions_ending() returns void
language plpgsql security definer set search_path = public as $$
declare a auctions;
begin
  for a in select * from auctions
           where not ending_notified and not closed_manually
             and starts_at <= now() and ends_at > now() and ends_at <= now() + interval '1 hour' loop
    insert into notifications (user_id, kind, plate)
      select distinct user_id, 'auctionEnding', a.plate_number from bids
      where auction_id = a.id and user_id is not null;
    update auctions set ending_notified = true where id = a.id;
  end loop;
end $$;
revoke execute on function public.notify_auctions_ending() from public, anon, authenticated;

-- 新车牌上架：通知所有有效的客户与代理
create or replace function public.notify_new_listing() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.status = 'available' then
    insert into notifications (user_id, kind, plate)
      select id, 'newListing', new.number from profiles where is_active and role <> 'admin';
  end if;
  return new;
end $$;
revoke execute on function public.notify_new_listing() from public, anon, authenticated;
drop trigger if exists plates_new_listing on public.plates;
create trigger plates_new_listing after insert on public.plates
  for each row execute function public.notify_new_listing();

-- 定时任务：每分钟结算已结束的竞标（生成中标单），并发出"即将结束"通知
create extension if not exists pg_cron;
select cron.unschedule(jobid) from cron.job where jobname in ('finalize-auctions', 'auctions-ending');
select cron.schedule('finalize-auctions', '* * * * *', 'select public.finalize_auctions()');
select cron.schedule('auctions-ending', '* * * * *', 'select public.notify_auctions_ending()');

-- ========== 6. 手机推送 ==========
create table if not exists public.device_tokens (
  token text primary key,
  user_id uuid not null references public.profiles on delete cascade,
  language text not null default 'zh',
  updated_at timestamptz not null default now()
);
create index if not exists device_tokens_user_idx on public.device_tokens (user_id);
alter table public.device_tokens enable row level security;
-- 没有表权限与 policy：只通过下面两个函数读写。

create or replace function public.register_device(p_token text, p_language text default 'zh') returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'signedOut'; end if;
  insert into device_tokens (token, user_id, language, updated_at)
  values (p_token, auth.uid(), coalesce(nullif(p_language, ''), 'zh'), now())
  on conflict (token) do update set user_id = excluded.user_id, language = excluded.language, updated_at = now();
end $$;

create or replace function public.unregister_device(p_token text) returns void
language plpgsql security definer set search_path = public as $$
begin
  delete from device_tokens where token = p_token and user_id = auth.uid();
end $$;
revoke execute on function public.register_device(text, text), public.unregister_device(text) from public, anon;
grant execute on function public.register_device(text, text), public.unregister_device(text) to authenticated;

-- 每条新通知交给 Edge Function "push" 发到手机
alter table public.notifications add column if not exists pushed_at timestamptz;
create extension if not exists pg_net;

create or replace function public.push_notification() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if exists (select 1 from device_tokens where user_id = new.user_id) then
    perform net.http_post(
      url := 'https://iindfuevwdfgnowsjose.supabase.co/functions/v1/push',
      body := jsonb_build_object('id', new.id),
      headers := '{"Content-Type": "application/json"}'::jsonb);
  end if;
  return new;
end $$;
revoke execute on function public.push_notification() from public, anon, authenticated;
drop trigger if exists notifications_push on public.notifications;
create trigger notifications_push after insert on public.notifications
  for each row execute function public.push_notification();
