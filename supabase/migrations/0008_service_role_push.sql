-- 推送函数（Edge Function push）用 service_role 读写通知与设备
grant usage on schema public to service_role;
grant select, update on public.notifications to service_role;
grant select, delete on public.device_tokens to service_role;
