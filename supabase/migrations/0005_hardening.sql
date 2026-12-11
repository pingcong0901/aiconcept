alter function public.my_day() set search_path = public;
alter function public.random_digits(integer) set search_path = public;
alter function public.is_system() set search_path = public;
revoke execute on function public.is_admin(), public.my_agent_code() from anon;

-- 本人可删除自己的头像 / 附件（Admin 可删任意附件）
create policy avatars_delete on storage.objects for delete to authenticated
  using (bucket_id = 'avatars' and name = auth.uid()::text || '.jpg');
create policy attachments_delete_admin on storage.objects for delete to authenticated
  using (bucket_id = 'attachments' and (public.is_admin() or (storage.foldername(name))[1] = auth.uid()::text));
