create extension if not exists pgcrypto;

create table public.profiles (
 id uuid primary key references auth.users(id) on delete cascade,
 nickname text not null check (char_length(nickname) between 1 and 30),
 gender text not null check (gender in ('man','woman','nonbinary')),
 wants text[] not null check (cardinality(wants) between 1 and 3 and wants <@ array['man','woman','nonbinary']::text[]),
 claimed_id text,
 student_state text not null default 'guest' check (student_state in ('guest','pending','verified')),
 suspended boolean not null default false,
 created_at timestamptz not null default now()
);
create table public.roster (registration_number text primary key, student_name text, batch text);
create table public.admissions (user_id uuid primary key references auth.users(id) on delete cascade, lease_until timestamptz not null);
create table public.match_queue (user_id uuid primary key references auth.users(id) on delete cascade, joined_at timestamptz not null default now());
create table public.conversations (id uuid primary key default gen_random_uuid(), user_a uuid not null references auth.users(id) on delete cascade, user_b uuid not null references auth.users(id) on delete cascade, created_at timestamptz not null default now(), check(user_a<>user_b));
create unique index conversations_pair on public.conversations (least(user_a,user_b),greatest(user_a,user_b));
create table public.messages (id uuid primary key default gen_random_uuid(), conversation_id uuid not null references public.conversations(id) on delete cascade, sender_id uuid not null references auth.users(id) on delete cascade, client_id uuid not null, body text not null check(char_length(body) between 1 and 2000), created_at timestamptz not null default now(), unique(sender_id,client_id));
create index messages_thread on public.messages(conversation_id,created_at,id);
create table public.blocks (blocker uuid not null references auth.users(id) on delete cascade, blocked uuid not null references auth.users(id) on delete cascade, primary key(blocker,blocked), check(blocker<>blocked));
create table public.reports (id uuid primary key default gen_random_uuid(), reporter_id uuid not null references auth.users(id) on delete cascade, reported_id uuid not null references auth.users(id) on delete cascade, conversation_id uuid not null references public.conversations(id) on delete cascade, reason text not null check(char_length(reason) between 1 and 1000), evidence jsonb not null default '[]', created_at timestamptz not null default now());
alter table public.profiles enable row level security;
alter table public.roster enable row level security;
alter table public.admissions enable row level security;
alter table public.match_queue enable row level security;
alter table public.conversations enable row level security;
alter table public.messages enable row level security;
alter table public.blocks enable row level security;
alter table public.reports enable row level security;

create function public.app_open() returns boolean language sql stable as $$select now() < timestamptz '2027-01-28 09:30:00+00'$$;
create table public.organizers (email text primary key);
alter table public.organizers enable row level security;
create function public.is_organizer() returns boolean language sql stable security definer set search_path=public,auth as $$select exists(select 1 from auth.users u join public.organizers o on lower(u.email)=lower(o.email) where u.id=auth.uid() and u.email_confirmed_at is not null)$$;
create function public.has_admission() returns boolean language sql stable security definer set search_path=public,auth as $$select exists(select 1 from public.admissions where user_id=auth.uid() and lease_until>now())$$;
create function public.assert_ready() returns void language plpgsql security definer set search_path=public,auth as $$begin if auth.uid() is null then raise exception 'Sign in first'; end if; if not public.app_open() then raise exception 'The event has closed'; end if; if exists(select 1 from public.profiles where id=auth.uid() and suspended) then raise exception 'Account suspended'; end if; end$$;

create function public.save_profile(p_nickname text,p_gender text,p_wants text[],p_claimed_id text) returns void language plpgsql security definer set search_path=public,auth as $$
declare old_claim text; old_state text;
begin
 perform public.assert_ready();
 if char_length(trim(p_nickname)) not between 1 and 30 or p_gender not in ('man','woman','nonbinary') or cardinality(p_wants) not between 1 and 3 or not (p_wants <@ array['man','woman','nonbinary']::text[]) then raise exception 'Invalid profile'; end if;
 if p_claimed_id is not null and char_length(trim(p_claimed_id)) not between 2 and 80 then raise exception 'Invalid student ID'; end if;
 select claimed_id,student_state into old_claim,old_state from public.profiles where id=auth.uid();
 insert into public.profiles(id,nickname,gender,wants,claimed_id,student_state) values(auth.uid(),trim(p_nickname),p_gender,p_wants,nullif(trim(p_claimed_id),''),case when p_claimed_id is null then 'guest' else 'pending' end)
 on conflict(id) do update set nickname=excluded.nickname,gender=excluded.gender,wants=excluded.wants,claimed_id=excluded.claimed_id,student_state=case when public.profiles.student_state='verified' and public.profiles.claimed_id is not distinct from excluded.claimed_id then 'verified' else excluded.student_state end;
 delete from public.match_queue where user_id=auth.uid();
end$$;

create function public.enter_room() returns boolean language plpgsql security definer set search_path=public,auth as $$
declare n int;
begin
 perform public.assert_ready();
 if not exists(select 1 from public.profiles where id=auth.uid()) then raise exception 'Set up your profile first'; end if;
 perform pg_advisory_xact_lock(73828321);
 delete from public.admissions where lease_until<=now();
 if exists(select 1 from public.admissions where user_id=auth.uid()) then update public.admissions set lease_until=now()+interval '1 minute' where user_id=auth.uid(); return true; end if;
 select count(*) into n from public.admissions;
 if n>=100 then return false; end if;
 insert into public.admissions(user_id,lease_until) values(auth.uid(),now()+interval '1 minute');
 return true;
end$$;
create function public.renew_admission() returns void language plpgsql security definer set search_path=public,auth as $$begin perform public.assert_ready(); update public.admissions set lease_until=now()+interval '1 minute' where user_id=auth.uid() and lease_until>now(); end$$;

create function public.find_match() returns uuid language plpgsql security definer set search_path=public,auth as $$
declare me public.profiles%rowtype; peer uuid; thread uuid;
begin
 perform public.assert_ready(); if not public.has_admission() then raise exception 'Join the room first'; end if;
 perform pg_advisory_xact_lock(73828322);
 select * into me from public.profiles where id=auth.uid();
 if me.id is null then raise exception 'Set up your profile first'; end if;
 if exists(select 1 from public.match_queue where user_id=auth.uid()) then return null; end if;
 delete from public.match_queue where user_id not in (select user_id from public.admissions where lease_until>now());
 select q.user_id into peer from public.match_queue q join public.profiles p on p.id=q.user_id join public.admissions a on a.user_id=q.user_id and a.lease_until>now()
 where q.user_id<>auth.uid() and not p.suspended and p.gender=any(me.wants) and me.gender=any(p.wants)
 and not exists(select 1 from public.blocks b where (b.blocker=auth.uid() and b.blocked=q.user_id) or (b.blocker=q.user_id and b.blocked=auth.uid()))
 order by exists(select 1 from public.conversations c where (c.user_a=auth.uid() and c.user_b=q.user_id) or (c.user_b=auth.uid() and c.user_a=q.user_id)),q.joined_at limit 1;
 if peer is null then insert into public.match_queue(user_id) values(auth.uid()); return null; end if;
 delete from public.match_queue where user_id=peer;
 insert into public.conversations(user_a,user_b) values(auth.uid(),peer) on conflict do nothing returning id into thread;
 if thread is null then select id into thread from public.conversations where (user_a=auth.uid() and user_b=peer) or (user_b=auth.uid() and user_a=peer); end if;
 return thread;
end$$;
create function public.cancel_search() returns void language plpgsql security definer set search_path=public,auth as $$begin delete from public.match_queue where user_id=auth.uid(); end$$;

create function public.app_state() returns jsonb language plpgsql security definer set search_path=public,auth as $$
declare result jsonb;
begin
 if auth.uid() is null then raise exception 'Sign in first'; end if;
 select jsonb_build_object('profile',(select to_jsonb(p)-'id'-'suspended' from public.profiles p where p.id=auth.uid()),'admitted',public.has_admission(),'queued',exists(select 1 from public.match_queue where user_id=auth.uid()),'organizer',public.is_organizer(),
 'conversations',coalesce((select jsonb_agg(jsonb_build_object('id',c.id,'peer_id',p.id,'nickname',p.nickname,'status',case when p.student_state='verified' then 'verified' else 'guest' end,'created_at',c.created_at) order by c.created_at desc) from public.conversations c join public.profiles p on p.id=case when c.user_a=auth.uid() then c.user_b else c.user_a end where c.user_a=auth.uid() or c.user_b=auth.uid()),'[]'::jsonb)) into result;
 return result;
end$$;
create function public.conversation_messages(p_conversation uuid) returns setof public.messages language plpgsql security definer set search_path=public,auth as $$
begin
 if not exists(select 1 from public.conversations where id=p_conversation and auth.uid() in (user_a,user_b)) then raise exception 'Conversation unavailable'; end if;
 return query select * from public.messages where conversation_id=p_conversation order by created_at,id limit 500;
end$$;
create function public.send_message(p_conversation uuid,p_body text,p_client_id uuid) returns uuid language plpgsql security definer set search_path=public,auth as $$
declare peer uuid; saved uuid;
begin
 perform public.assert_ready(); if not public.has_admission() then raise exception 'Join the room first'; end if;
 select case when user_a=auth.uid() then user_b else user_a end into peer from public.conversations where id=p_conversation and auth.uid() in (user_a,user_b);
 if peer is null then raise exception 'Conversation unavailable'; end if;
 perform pg_advisory_xact_lock(hashtext(least(auth.uid()::text,peer::text)||greatest(auth.uid()::text,peer::text)));
 if exists(select 1 from public.blocks where (blocker=auth.uid() and blocked=peer) or (blocker=peer and blocked=auth.uid())) then raise exception 'Contact blocked'; end if;
 if exists(select 1 from public.profiles where id=peer and suspended) then raise exception 'Contact unavailable'; end if;
 if char_length(trim(p_body)) not between 1 and 2000 then raise exception 'Invalid message'; end if;
 insert into public.messages(conversation_id,sender_id,client_id,body) values(p_conversation,auth.uid(),p_client_id,trim(p_body)) on conflict(sender_id,client_id) do update set client_id=excluded.client_id returning id into saved;
 return saved;
end$$;
create function public.block_user(p_user uuid) returns void language plpgsql security definer set search_path=public,auth as $$
begin
 if auth.uid() is null or p_user=auth.uid() then raise exception 'Invalid block'; end if;
 if not exists(select 1 from public.conversations where (user_a=auth.uid() and user_b=p_user) or (user_b=auth.uid() and user_a=p_user)) then raise exception 'No conversation'; end if;
 perform pg_advisory_xact_lock(hashtext(least(auth.uid()::text,p_user::text)||greatest(auth.uid()::text,p_user::text)));
 insert into public.blocks(blocker,blocked) values(auth.uid(),p_user) on conflict do nothing;
 delete from public.match_queue where user_id in (auth.uid(),p_user);
end$$;
create function public.submit_report(p_conversation uuid,p_message_ids uuid[],p_reason text) returns uuid language plpgsql security definer set search_path=public,auth as $$
declare peer uuid; evidence jsonb; rid uuid;
begin
 if auth.uid() is null then raise exception 'Sign in first'; end if;
 if not public.app_open() then raise exception 'The event has closed'; end if;
 select case when user_a=auth.uid() then user_b else user_a end into peer from public.conversations where id=p_conversation and auth.uid() in (user_a,user_b);
 if peer is null then raise exception 'Conversation unavailable'; end if;
 if char_length(trim(p_reason)) not between 1 and 1000 or cardinality(p_message_ids)>20 then raise exception 'Invalid report'; end if;
 if exists(select 1 from unnest(p_message_ids) mid where not exists(select 1 from public.messages where id=mid and conversation_id=p_conversation)) then raise exception 'Invalid evidence'; end if;
 select coalesce(jsonb_agg(jsonb_build_object('id',id,'sender_id',sender_id,'body',body,'created_at',created_at) order by created_at),'[]'::jsonb) into evidence from public.messages where id=any(p_message_ids) and conversation_id=p_conversation;
 insert into public.reports(reporter_id,reported_id,conversation_id,reason,evidence) values(auth.uid(),peer,p_conversation,trim(p_reason),evidence) returning id into rid;
 return rid;
end$$;
create function public.organizer_state() returns jsonb language plpgsql security definer set search_path=public,auth as $$
begin
 if not public.is_organizer() then raise exception 'Organizer only'; end if;
 return jsonb_build_object('pending',coalesce((select jsonb_agg(jsonb_build_object('id',id,'nickname',nickname,'claimed_id',claimed_id)) from public.profiles where student_state='pending'),'[]'::jsonb),'reports',coalesce((select jsonb_agg(jsonb_build_object('id',id,'reason',reason,'reported_id',reported_id,'evidence',evidence,'created_at',created_at)) from public.reports),'[]'::jsonb));
end$$;
create function public.organizer_approve(p_user uuid) returns void language plpgsql security definer set search_path=public,auth as $$
declare claim text;
begin
 if not public.is_organizer() then raise exception 'Organizer only'; end if;
 select claimed_id into claim from public.profiles where id=p_user and student_state='pending';
 if claim is null or not exists(select 1 from public.roster where registration_number=claim) then raise exception 'Roster verification required'; end if;
 if exists(select 1 from public.profiles where id<>p_user and claimed_id=claim and student_state='verified') then raise exception 'Already verified'; end if;
 update public.profiles set student_state='verified' where id=p_user;
end$$;
create function public.organizer_suspend(p_user uuid) returns void language plpgsql security definer set search_path=public,auth as $$begin if not public.is_organizer() then raise exception 'Organizer only'; end if; update public.profiles set suspended=true where id=p_user; delete from public.admissions where user_id=p_user; delete from public.match_queue where user_id=p_user; end$$;
revoke all on function public.app_open() from public,anon;
revoke all on function public.is_organizer() from public,anon;
revoke all on function public.has_admission() from public,anon;
revoke all on function public.assert_ready() from public,anon;
grant execute on all functions in schema public to authenticated;

