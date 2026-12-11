-- 存储桶：订单照片/文件（私有）、头像（公开读取）
insert into storage.buckets (id, name, public, file_size_limit)
values ('attachments', 'attachments', false, 10485760),
       ('avatars', 'avatars', true, 2097152)
on conflict (id) do nothing;

-- attachments：路径 {用户ID}/{订单ID}/{文件名}；本人上传，本人 / Admin / 推荐代理可读
create policy attachments_upload on storage.objects for insert to authenticated
  with check (bucket_id = 'attachments' and (storage.foldername(name))[1] = auth.uid()::text);
create policy attachments_read on storage.objects for select to authenticated
  using (bucket_id = 'attachments' and (
    (storage.foldername(name))[1] = auth.uid()::text
    or public.is_admin()
    or exists (select 1 from public.applications a
               where a.id::text = (storage.foldername(name))[2]
                 and upper(a.referrer_code) = public.my_agent_code())));

-- avatars：路径 {用户ID}.jpg；本人可写
create policy avatars_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'avatars' and name = auth.uid()::text || '.jpg');
create policy avatars_update on storage.objects for update to authenticated
  using (bucket_id = 'avatars' and name = auth.uid()::text || '.jpg');
