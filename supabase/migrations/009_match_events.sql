alter table public.conversations add column last_matched_at timestamptz;
update public.conversations set last_matched_at=created_at;
alter table public.conversations alter column last_matched_at set default now();
alter table public.conversations alter column last_matched_at set not null;
create or replace function public.find_match() returns uuid language plpgsql security definer set search_path=public,auth as $$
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
 insert into public.conversations(user_a,user_b) values(auth.uid(),peer) on conflict (least(user_a,user_b),greatest(user_a,user_b)) do update set last_matched_at=clock_timestamp() returning id into thread;
 if thread is null then select id into thread from public.conversations where (user_a=auth.uid() and user_b=peer) or (user_b=auth.uid() and user_a=peer); end if;
 return thread;
end$$;
create or replace function public.app_state_v2() returns jsonb language plpgsql security definer set search_path=public,auth as $$
begin
 if auth.uid() is null then raise exception 'Sign in first'; end if;
 return jsonb_build_object('profile',(select jsonb_build_object('nickname',nickname,'gender',gender,'wants',wants,'participant_type',participant_type) from public.profiles where id=auth.uid()),'admitted',public.has_admission(),'queued',public.has_admission() and exists(select 1 from public.match_queue where user_id=auth.uid()),'paused',public.activity_paused(),
 'conversations',coalesce((select jsonb_agg(jsonb_build_object('id',c.id,'peer_id',p.id,'nickname',p.nickname,'status',p.participant_type,'created_at',c.created_at,'last_matched_at',c.last_matched_at,'last_message_at',(select max(created_at) from public.messages where conversation_id=c.id),'last_message',(select body from public.messages where conversation_id=c.id order by created_at desc,id desc limit 1),'last_sender_id',(select sender_id from public.messages where conversation_id=c.id order by created_at desc,id desc limit 1),'blocked',exists(select 1 from public.blocks b where (b.blocker=auth.uid() and b.blocked=p.id) or (b.blocker=p.id and b.blocked=auth.uid()))) order by coalesce((select max(created_at) from public.messages where conversation_id=c.id),c.created_at) desc) from public.conversations c join public.profiles p on p.id=case when c.user_a=auth.uid() then c.user_b else c.user_a end where auth.uid() in(c.user_a,c.user_b)),'[]'::jsonb));
end$$;
