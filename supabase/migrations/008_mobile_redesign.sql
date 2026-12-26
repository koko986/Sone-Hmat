alter table public.profiles add column participant_type text not null default 'outsider' check(participant_type in ('student','outsider'));
update public.profiles set participant_type='student' where claimed_id is not null or student_state in ('pending','verified');

create function public.save_profile_v2(p_nickname text,p_gender text,p_wants text[],p_participant_type text) returns void language plpgsql security definer set search_path=public,auth as $$
begin
 perform public.assert_ready(); perform pg_advisory_xact_lock(73828322);
 if p_nickname is null or char_length(trim(p_nickname)) not between 1 and 30 or p_gender is null or p_gender not in ('man','woman','nonbinary') or p_wants is null or cardinality(p_wants) not between 1 and 3 or array_position(p_wants,null) is not null or not(p_wants <@ array['man','woman','nonbinary']::text[]) or p_participant_type is null or p_participant_type not in ('student','outsider') then raise exception 'Please complete your profile'; end if;
 insert into public.profiles(id,nickname,gender,wants,participant_type) values(auth.uid(),trim(p_nickname),p_gender,p_wants,p_participant_type)
 on conflict(id) do update set nickname=excluded.nickname,gender=excluded.gender,wants=excluded.wants,participant_type=excluded.participant_type;
 delete from public.match_queue where user_id=auth.uid();
end$$;
create function public.app_state_v2() returns jsonb language plpgsql security definer set search_path=public,auth as $$
begin
 if auth.uid() is null then raise exception 'Sign in first'; end if;
 return jsonb_build_object('profile',(select jsonb_build_object('nickname',nickname,'gender',gender,'wants',wants,'participant_type',participant_type) from public.profiles where id=auth.uid()),'admitted',public.has_admission(),'queued',exists(select 1 from public.match_queue where user_id=auth.uid()),'paused',public.activity_paused(),
 'conversations',coalesce((select jsonb_agg(jsonb_build_object('id',c.id,'peer_id',p.id,'nickname',p.nickname,'status',p.participant_type,'created_at',c.created_at,'last_message_at',(select max(created_at) from public.messages where conversation_id=c.id),'last_message',(select body from public.messages where conversation_id=c.id order by created_at desc,id desc limit 1),'last_sender_id',(select sender_id from public.messages where conversation_id=c.id order by created_at desc,id desc limit 1),'blocked',exists(select 1 from public.blocks b where (b.blocker=auth.uid() and b.blocked=p.id) or (b.blocker=p.id and b.blocked=auth.uid()))) order by coalesce((select max(created_at) from public.messages where conversation_id=c.id),c.created_at) desc) from public.conversations c join public.profiles p on p.id=case when c.user_a=auth.uid() then c.user_b else c.user_a end where auth.uid() in(c.user_a,c.user_b)),'[]'::jsonb));
end$$;
create function public.message_page(p_conversation uuid,p_before timestamptz default null,p_before_id uuid default null) returns setof public.messages language plpgsql security definer set search_path=public,auth as $$
begin
 if not exists(select 1 from public.conversations where id=p_conversation and auth.uid() in(user_a,user_b)) then raise exception 'Conversation unavailable'; end if;
 return query select m.* from (select * from public.messages where conversation_id=p_conversation and (p_before is null or (created_at,id)<(p_before,coalesce(p_before_id,'ffffffff-ffff-ffff-ffff-ffffffffffff'::uuid))) order by created_at desc,id desc limit 60) m order by m.created_at,m.id;
end$$;
create or replace function public.is_organizer() returns boolean language sql stable security definer set search_path=public,auth as $$select false$$;
revoke all on function public.organizer_state(),public.organizer_approve(uuid),public.organizer_suspend(uuid),public.organizer_set_pause(boolean),public.import_roster(jsonb) from public,anon,authenticated;
revoke all on function public.save_profile_v2(text,text,text[],text),public.app_state_v2(),public.message_page(uuid,timestamptz,uuid) from public,anon;
grant execute on function public.save_profile_v2(text,text,text[],text),public.app_state_v2(),public.message_page(uuid,timestamptz,uuid) to authenticated;
