create or replace function public.block_user(p_user uuid) returns void language plpgsql security definer set search_path=public,auth as $$
begin
 if auth.uid() is null or p_user=auth.uid() then raise exception 'Invalid block'; end if;
 if not exists(select 1 from public.conversations where (user_a=auth.uid() and user_b=p_user) or (user_b=auth.uid() and user_a=p_user)) then raise exception 'No conversation'; end if;
 perform pg_advisory_xact_lock(73828322);
 perform pg_advisory_xact_lock(hashtext(least(auth.uid()::text,p_user::text)||greatest(auth.uid()::text,p_user::text)));
 insert into public.blocks(blocker,blocked) values(auth.uid(),p_user) on conflict do nothing;
end$$;
create or replace function public.cleanup_closed_event() returns void language plpgsql security definer set search_path=public,auth,cron as $$
begin
 if now()<timestamptz '2027-01-28 09:30:00+00' then raise exception 'Too early'; end if;
 delete from auth.users;
 truncate public.push_jobs,public.push_subscriptions,public.reports,public.messages,public.conversations,public.blocks,public.match_queue,public.admissions,public.profiles,public.roster,public.organizers cascade;
 if exists(select 1 from cron.job where jobname='sone-hmat-push-retry') then perform cron.unschedule('sone-hmat-push-retry'); end if;
end$$;
revoke all on function public.cleanup_closed_event() from public,anon,authenticated;
