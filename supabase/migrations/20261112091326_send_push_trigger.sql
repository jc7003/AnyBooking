-- M5.4 notifications INSERT → Edge Function send-push（docs/06 §10、docs/02 §3）
-- 以 pg_net 非同步呼叫（交易提交後才送出，不會拖慢寫入通知的交易）。
-- 網址與共享密鑰存在 Vault，每個環境各自設定：
--   select vault.create_secret('https://<ref>.supabase.co/functions/v1/send-push', 'send_push_url');
--   select vault.create_secret('<與 Edge Function 的 PUSH_WEBHOOK_SECRET 相同>', 'send_push_secret');
-- 未設定時不呼叫（例如跑 pgTAP 時）。

create function public.send_push_on_notification()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_url    text;
  v_secret text;
begin
  select decrypted_secret into v_url from vault.decrypted_secrets where name = 'send_push_url';
  select decrypted_secret into v_secret from vault.decrypted_secrets where name = 'send_push_secret';
  if v_url is null or v_secret is null then
    return null;
  end if;

  perform net.http_post(
    url     := v_url,
    body    := jsonb_build_object('type', 'INSERT', 'table', 'notifications', 'record', to_jsonb(new)),
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-webhook-secret', v_secret),
    timeout_milliseconds := 10000
  );
  return null;
end;
$$;

create trigger send_push
  after insert on public.notifications
  for each row execute function public.send_push_on_notification();

revoke execute on function public.send_push_on_notification() from public, anon, authenticated;
