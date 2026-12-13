-- 修复：attachments_read 里的 name 被解析成 applications.name（申请人姓名），
-- 导致推荐代理看不到客户的附件。改为明确引用 storage.objects.name。
drop policy if exists attachments_read on storage.objects;
create policy attachments_read on storage.objects for select to authenticated
  using (bucket_id = 'attachments' and (
    (storage.foldername(objects.name))[1] = auth.uid()::text
    or public.is_admin()
    or exists (select 1 from public.applications a
               where a.id::text = (storage.foldername(objects.name))[2]
                 and upper(a.referrer_code) = public.my_agent_code())));
