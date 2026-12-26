create index messages_sender_time on public.messages(sender_id,created_at desc);
create index reports_sender_time on public.reports(reporter_id,created_at desc);
create function public.check_message_rate() returns trigger language plpgsql security definer set search_path=public,auth as $$
begin
 if (select count(*) from public.messages where sender_id=new.sender_id and created_at>now()-interval '10 seconds')>=5 then raise exception 'Please slow down'; end if;
 return new;
end$$;
create trigger limit_message_rate before insert on public.messages for each row execute function public.check_message_rate();
create function public.check_report_rate() returns trigger language plpgsql security definer set search_path=public,auth as $$
begin
 if (select count(*) from public.reports where reporter_id=new.reporter_id and created_at>now()-interval '1 day')>=5 then raise exception 'Report limit reached'; end if;
 return new;
end$$;
create trigger limit_report_rate before insert on public.reports for each row execute function public.check_report_rate();
revoke all on function public.check_message_rate(),public.check_report_rate() from public,anon,authenticated;
