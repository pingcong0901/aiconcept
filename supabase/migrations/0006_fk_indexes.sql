-- 外键索引（性能建议）
create index if not exists attachments_application_idx on public.attachments (application_id);
create index if not exists bids_user_idx on public.bids (user_id);
create index if not exists commissions_agent_idx on public.commissions (agent_id);
create index if not exists deposit_holds_auction_idx on public.deposit_holds (auction_id);
create index if not exists invite_codes_owner_idx on public.invite_codes (owner_id);
create index if not exists prize_entries_user_idx on public.prize_entries (user_id);
create index if not exists wallet_requests_user_idx on public.wallet_requests (user_id);
create index if not exists wallet_requests_processed_by_idx on public.wallet_requests (processed_by);
