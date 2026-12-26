create extension if not exists pg_cron;
create or replace function public.run_one_time_cleanup() returns void language plpgsql security definer set search_path=public,auth,cron as $$
begin
 if now() >= timestamptz '2027-01-28 09:30:00+00' then
   perform public.cleanup_closed_event();
   perform cron.unschedule('sone-hmat-one-time-cleanup');
 end if;
end$$;
revoke all on function public.run_one_time_cleanup() from public,anon,authenticated;
select cron.schedule('sone-hmat-one-time-cleanup','* * * * *','select public.run_one_time_cleanup()');
