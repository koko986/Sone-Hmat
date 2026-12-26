create function public.member_of(p_conversation uuid) returns boolean language sql stable security definer set search_path=public,auth as $$select exists(select 1 from public.conversations where id=p_conversation and auth.uid() in (user_a,user_b))$$;
revoke all on function public.member_of(uuid) from public,anon;
grant execute on function public.member_of(uuid) to authenticated;
create policy participant_message_read on public.messages for select to authenticated using(public.member_of(conversation_id));
alter publication supabase_realtime add table public.messages;
