-- 从线上数据库 pg_policies 直接导出的现行策略（2026-12-13，已包含 0009 修复）
-- 角色说明：anon = 未登录访客；authenticated = 已登录用户（客户/代理/管理员由 is_admin()、my_agent_code() 区分）
-- admin_emails、counters、device_tokens 开启 RLS 但无策略 = App 完全不能直接访问

-- ===================== public 表 =====================

create policy applications_admin_update on public.applications as PERMISSIVE for UPDATE to authenticated
  using (is_admin())
  with check (is_admin());

create policy applications_insert on public.applications as PERMISSIVE for INSERT to authenticated
  with check ((user_id = auth.uid()));

create policy applications_select on public.applications as PERMISSIVE for SELECT to authenticated
  using (((user_id = auth.uid()) OR is_admin() OR (upper(referrer_code) = my_agent_code())));

create policy attachments_insert on public.attachments as PERMISSIVE for INSERT to authenticated
  with check ((EXISTS ( SELECT 1
   FROM applications a
  WHERE ((a.id = attachments.application_id) AND (a.user_id = auth.uid())))));

create policy attachments_select on public.attachments as PERMISSIVE for SELECT to authenticated
  using ((is_admin() OR (EXISTS ( SELECT 1
   FROM applications a
  WHERE ((a.id = attachments.application_id) AND ((a.user_id = auth.uid()) OR (upper(a.referrer_code) = my_agent_code())))))));

create policy auctions_admin on public.auctions as PERMISSIVE for ALL to authenticated
  using (is_admin())
  with check (is_admin());

create policy auctions_read on public.auctions as PERMISSIVE for SELECT to anon, authenticated
  using (true);

create policy bids_read on public.bids as PERMISSIVE for SELECT to anon, authenticated
  using (true);

create policy commissions_admin on public.commissions as PERMISSIVE for ALL to authenticated
  using (is_admin())
  with check (is_admin());

create policy commissions_select on public.commissions as PERMISSIVE for SELECT to authenticated
  using (((agent_id = auth.uid()) OR is_admin()));

create policy consents_insert on public.consents as PERMISSIVE for INSERT to authenticated
  with check ((user_id = auth.uid()));

create policy consents_select on public.consents as PERMISSIVE for SELECT to authenticated
  using (((user_id = auth.uid()) OR is_admin()));

create policy holds_select on public.deposit_holds as PERMISSIVE for SELECT to authenticated
  using (((user_id = auth.uid()) OR is_admin()));

create policy invite_codes_select on public.invite_codes as PERMISSIVE for SELECT to authenticated
  using (((owner_id = auth.uid()) OR is_admin()));

create policy notifications_select on public.notifications as PERMISSIVE for SELECT to authenticated
  using ((user_id = auth.uid()));

create policy notifications_update on public.notifications as PERMISSIVE for UPDATE to authenticated
  using ((user_id = auth.uid()))
  with check ((user_id = auth.uid()));

create policy plates_admin on public.plates as PERMISSIVE for ALL to authenticated
  using (is_admin())
  with check (is_admin());

create policy plates_read on public.plates as PERMISSIVE for SELECT to anon, authenticated
  using (true);

create policy prize_entries_select on public.prize_entries as PERMISSIVE for SELECT to authenticated
  using (((user_id = auth.uid()) OR is_admin()));

create policy prize_pools_admin on public.prize_pools as PERMISSIVE for ALL to authenticated
  using (is_admin())
  with check (is_admin());

create policy prize_pools_read on public.prize_pools as PERMISSIVE for SELECT to anon, authenticated
  using (true);

create policy profiles_admin_update on public.profiles as PERMISSIVE for UPDATE to authenticated
  using (is_admin())
  with check (is_admin());

create policy profiles_select on public.profiles as PERMISSIVE for SELECT to authenticated
  using (((id = auth.uid()) OR is_admin() OR (upper(referrer_code) = my_agent_code())));

create policy profiles_update_own on public.profiles as PERMISSIVE for UPDATE to authenticated
  using ((id = auth.uid()))
  with check ((id = auth.uid()));

create policy wallet_requests_select on public.wallet_requests as PERMISSIVE for SELECT to authenticated
  using (((user_id = auth.uid()) OR is_admin()));

create policy wallet_tx_select on public.wallet_transactions as PERMISSIVE for SELECT to authenticated
  using (((user_id = auth.uid()) OR is_admin()));

-- ===================== storage.objects =====================

create policy attachments_delete_admin on storage.objects as PERMISSIVE for DELETE to authenticated
  using (((bucket_id = 'attachments'::text) AND (is_admin() OR ((storage.foldername(name))[1] = (auth.uid())::text))));

create policy attachments_read on storage.objects as PERMISSIVE for SELECT to authenticated
  using (((bucket_id = 'attachments'::text) AND (((storage.foldername(name))[1] = (auth.uid())::text) OR is_admin() OR (EXISTS ( SELECT 1
   FROM applications a
  WHERE (((a.id)::text = (storage.foldername(objects.name))[2]) AND (upper(a.referrer_code) = my_agent_code())))))));

create policy attachments_upload on storage.objects as PERMISSIVE for INSERT to authenticated
  with check (((bucket_id = 'attachments'::text) AND ((storage.foldername(name))[1] = (auth.uid())::text)));

create policy avatars_delete on storage.objects as PERMISSIVE for DELETE to authenticated
  using (((bucket_id = 'avatars'::text) AND (name = ((auth.uid())::text || '.jpg'::text))));

create policy avatars_insert on storage.objects as PERMISSIVE for INSERT to authenticated
  with check (((bucket_id = 'avatars'::text) AND (name = ((auth.uid())::text || '.jpg'::text))));

create policy avatars_select on storage.objects as PERMISSIVE for SELECT to authenticated
  using (((bucket_id = 'avatars'::text) AND (name = ((auth.uid())::text || '.jpg'::text))));

create policy avatars_update on storage.objects as PERMISSIVE for UPDATE to authenticated
  using (((bucket_id = 'avatars'::text) AND (name = ((auth.uid())::text || '.jpg'::text))));
