alter table public.push_jobs add column dispatch_attempts integer not null default 0;
create or replace function public.dispatch_push_job(p_job uuid) returns void language plpgsql security definer set search_path=public,auth,net as $$
declare token text; claimed uuid;
begin
 select dispatch_token into token from public.push_config where id and public_key is not null;
 if token is null or not public.app_open() then return; end if;
 update public.push_jobs set dispatch_attempts=dispatch_attempts+1,updated_at=now() where id=p_job and status='pending' and attempts<3 and dispatch_attempts<5 returning id into claimed;
 if claimed is null then return; end if;
 begin
  perform net.http_post(url:='https://vezmcwgcdffytudocwwq.supabase.co/functions/v1/push-delivery',headers:=jsonb_build_object('Content-Type','application/json','x-notify-token',token),body:=jsonb_build_object('job_id',p_job),timeout_milliseconds:=10000);
 exception when others then
  null;
 end;
end$$;
create or replace function public.retry_push_jobs() returns void language plpgsql security definer set search_path=public,auth as $$
declare item record;
begin
 if not public.app_open() then return; end if;
 update public.push_jobs set status='failed',updated_at=now() where status in('sending','pending') and updated_at<now()-interval '3 minutes' and (attempts>=3 or dispatch_attempts>=5);
 update public.push_jobs set status='pending',updated_at=now() where status='sending' and updated_at<now()-interval '3 minutes' and attempts<3 and dispatch_attempts<5;
 for item in select id from public.push_jobs where status='pending' and attempts<3 and dispatch_attempts<5 and updated_at<now()-interval '1 minute' order by created_at limit 20 loop perform public.dispatch_push_job(item.id); end loop;
end$$;
revoke all on function public.dispatch_push_job(uuid),public.retry_push_jobs() from public,anon,authenticated;
