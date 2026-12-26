create extension if not exists pg_net with schema extensions;
create table public.push_config(id boolean primary key default true check(id), public_key text, private_key text, dispatch_token text not null default encode(gen_random_bytes(32),'hex'));
insert into public.push_config(id) values(true);
create table public.push_subscriptions(endpoint text primary key,user_id uuid not null references auth.users(id) on delete cascade,subscription jsonb not null,created_at timestamptz not null default now());
create index push_user on public.push_subscriptions(user_id);
create table public.push_jobs(id uuid primary key default gen_random_uuid(),user_id uuid not null references auth.users(id) on delete cascade,conversation_id uuid references public.conversations(id) on delete cascade,kind text not null check(kind in('message','match','test')),status text not null default 'pending' check(status in('pending','sending','sent','failed')),attempts integer not null default 0,created_at timestamptz not null default now(),updated_at timestamptz not null default now());
create index push_pending on public.push_jobs(status,created_at);
alter table public.push_config enable row level security;
alter table public.push_subscriptions enable row level security;
alter table public.push_jobs enable row level security;
revoke all on public.push_config,public.push_jobs,public.push_subscriptions from public,anon,authenticated;
grant all on public.push_config,public.push_jobs,public.push_subscriptions to service_role;
create function public.push_public_key() returns text language plpgsql security definer set search_path=public,auth as $$begin perform public.assert_ready(); return (select public_key from public.push_config where id); end$$;
create function public.has_push_subscription(p_endpoint text) returns boolean language sql stable security definer set search_path=public,auth as $$select exists(select 1 from public.push_subscriptions where endpoint=p_endpoint and user_id=auth.uid())$$;
create function public.register_push(p_subscription jsonb) returns void language plpgsql security definer set search_path=public,auth as $$
declare endpoint_value text:=p_subscription->>'endpoint';
begin
 perform public.assert_ready();
 if endpoint_value is null or char_length(endpoint_value)>2048 or endpoint_value !~ '^https://(fcm\.googleapis\.com|updates\.push\.services\.mozilla\.com|web\.push\.apple\.com|[a-z0-9.-]+\.notify\.windows\.com)/' then raise exception 'Unsupported notification provider'; end if;
 if coalesce(p_subscription->'keys'->>'p256dh','') !~ '^[A-Za-z0-9_-]{80,100}$' or coalesce(p_subscription->'keys'->>'auth','') !~ '^[A-Za-z0-9_-]{20,30}$' then raise exception 'Invalid push subscription'; end if;
 if (select count(*) from public.push_subscriptions where user_id=auth.uid() and endpoint<>endpoint_value)>=4 then raise exception 'Notifications are limited to four browsers per account'; end if;
 insert into public.push_subscriptions(endpoint,user_id,subscription) values(endpoint_value,auth.uid(),jsonb_build_object('endpoint',endpoint_value,'keys',p_subscription->'keys')) on conflict(endpoint) do update set user_id=auth.uid(),subscription=excluded.subscription;
end$$;
create function public.unregister_push(p_endpoint text) returns void language plpgsql security definer set search_path=public,auth as $$begin delete from public.push_subscriptions where endpoint=p_endpoint and user_id=auth.uid(); end$$;
create function public.dispatch_push_job(p_job uuid) returns void language plpgsql security definer set search_path=public,auth,net as $$
declare token text;
begin
 select dispatch_token into token from public.push_config where id and public_key is not null;
 if token is null or not public.app_open() then return; end if;
 perform net.http_post(url:='https://vezmcwgcdffytudocwwq.supabase.co/functions/v1/push-delivery',headers:=jsonb_build_object('Content-Type','application/json','x-notify-token',token),body:=jsonb_build_object('job_id',p_job),timeout_milliseconds:=10000);
end$$;
create function public.enqueue_push(p_user uuid,p_conversation uuid,p_kind text) returns void language plpgsql security definer set search_path=public,auth as $$
declare job uuid;
begin
 if not public.app_open() or not exists(select 1 from public.push_subscriptions where user_id=p_user) then return; end if;
 insert into public.push_jobs(user_id,conversation_id,kind) values(p_user,p_conversation,p_kind) returning id into job;
 perform public.dispatch_push_job(job);
end$$;
create function public.notify_new_message() returns trigger language plpgsql security definer set search_path=public,auth as $$
declare recipient uuid;
begin
 select case when user_a=new.sender_id then user_b else user_a end into recipient from public.conversations where id=new.conversation_id;
 perform public.enqueue_push(recipient,new.conversation_id,'message'); return new;
end$$;
create trigger message_push after insert on public.messages for each row execute function public.notify_new_message();
create function public.notify_match() returns trigger language plpgsql security definer set search_path=public,auth as $$
begin
 perform public.enqueue_push(new.user_a,new.id,'match'); perform public.enqueue_push(new.user_b,new.id,'match'); return new;
end$$;
create trigger match_push after insert or update of last_matched_at on public.conversations for each row execute function public.notify_match();
create function public.claim_push_job(p_job uuid) returns jsonb language plpgsql security definer set search_path=public,auth as $$
declare claimed public.push_jobs%rowtype;
begin
 update public.push_jobs set status='sending',attempts=attempts+1,updated_at=now() where id=p_job and status='pending' and attempts<3 returning * into claimed;
 if claimed.id is null then return null; end if; return to_jsonb(claimed);
end$$;
create function public.request_test_push() returns void language plpgsql security definer set search_path=public,auth as $$
begin
 perform public.assert_ready();
 if (select count(*) from public.push_jobs where user_id=auth.uid() and kind='test' and created_at>now()-interval '10 minutes')>=3 then raise exception 'Try another test notification in a few minutes'; end if;
 if not exists(select 1 from public.push_subscriptions where user_id=auth.uid()) then raise exception 'Enable notifications on this device first'; end if;
 perform public.enqueue_push(auth.uid(),null,'test');
end$$;
create function public.retry_push_jobs() returns void language plpgsql security definer set search_path=public,auth as $$
declare item record;
begin
 if not public.app_open() then return; end if;
 update public.push_jobs set status='pending',updated_at=now() where status='sending' and updated_at<now()-interval '3 minutes' and attempts<3;
 for item in select id from public.push_jobs where status='pending' and attempts<3 and updated_at<now()-interval '1 minute' order by created_at limit 20 loop perform public.dispatch_push_job(item.id); end loop;
end$$;
select cron.schedule('sone-hmat-push-retry','* * * * *','select public.retry_push_jobs()');
revoke all on function public.push_public_key(),public.has_push_subscription(text),public.register_push(jsonb),public.unregister_push(text),public.request_test_push() from public,anon;
grant execute on function public.push_public_key(),public.has_push_subscription(text),public.register_push(jsonb),public.unregister_push(text),public.request_test_push() to authenticated;
revoke all on function public.dispatch_push_job(uuid),public.enqueue_push(uuid,uuid,text),public.notify_new_message(),public.notify_match(),public.claim_push_job(uuid),public.retry_push_jobs() from public,anon,authenticated;
grant execute on function public.claim_push_job(uuid) to service_role;
