-- Pengingat harian (PRD F8): panggil Edge Function "reminders" setiap hari pukul 07.00 WIB (00.00 UTC).
-- Dijalankan sekali di database ONLINE (SQL Editor). Aman dijalankan ulang: jadwal & kata sandi diperbarui.
--
-- Sebelum menjalankan, ganti ISI_CRON_SECRET dengan nilai CRON_SECRET yang sama dengan secret Edge Function.
-- JANGAN menyimpan nilai aslinya di berkas ini (berkas ini ikut git).
--
-- Berhenti sementara : select cron.unschedule('growell-pengingat-harian');
-- Riwayat jalan      : select status, start_time, return_message from cron.job_run_details order by start_time desc limit 10;
-- Jawaban fungsi     : select status_code, content, created from net._http_response order by created desc limit 10;

create extension if not exists pg_cron with schema pg_catalog;
create extension if not exists pg_net with schema extensions;

do $$
declare
  v_id uuid;
  v_secret text := 'ISI_CRON_SECRET';
begin
  if v_secret = 'ISI_' || 'CRON_SECRET' then
    raise exception 'Ganti ISI_CRON_SECRET dengan nilai CRON_SECRET terlebih dahulu.';
  end if;
  select id into v_id from vault.secrets where name = 'growell_cron_secret';
  if v_id is null then
    perform vault.create_secret(v_secret, 'growell_cron_secret', 'Kata sandi Edge Function reminders');
  else
    perform vault.update_secret(v_id, v_secret);
  end if;
end $$;

select cron.schedule(
  'growell-pengingat-harian',
  '0 0 * * *',
  $job$
  select net.http_post(
    url := 'https://zreumtxexbpufxdfdmpw.supabase.co/functions/v1/reminders',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-cron-secret', (select decrypted_secret from vault.decrypted_secrets where name = 'growell_cron_secret')
    ),
    body := '{}'::jsonb,
    timeout_milliseconds := 30000
  );
  $job$
);
