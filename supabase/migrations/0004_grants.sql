-- 表权限（实际可见范围由 RLS 决定）
grant usage on schema public to anon, authenticated;
grant select on public.plates, public.auctions, public.bids, public.prize_pools to anon;
grant select on public.profiles, public.invite_codes, public.plates, public.auctions, public.bids,
  public.deposit_holds, public.applications, public.attachments, public.prize_pools, public.prize_entries,
  public.wallet_transactions, public.wallet_requests, public.notifications, public.commissions, public.consents
  to authenticated;
grant insert, update, delete on public.plates, public.auctions, public.prize_pools, public.commissions to authenticated;
grant insert on public.applications, public.attachments, public.consents to authenticated;
grant update on public.applications, public.notifications to authenticated;
grant update (name, phone, phone_country, email, state, avatar_url, role, is_active) on public.profiles to authenticated;

-- 头像：本人可读自己的对象（覆盖上传需要）
create policy avatars_select on storage.objects for select to authenticated
  using (bucket_id = 'avatars' and name = auth.uid()::text || '.jpg');
