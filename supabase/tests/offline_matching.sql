begin;
insert into auth.users(id,email,aud,role,email_confirmed_at) values ('30000000-0000-4000-8000-000000000001','offline-a@example.invalid','authenticated','authenticated',now()),('30000000-0000-4000-8000-000000000002','offline-b@example.invalid','authenticated','authenticated',now());
select set_config('request.jwt.claim.sub','30000000-0000-4000-8000-000000000001',true);
select public.save_profile_v2('Offline A','man',array['woman'],'outsider');
insert into public.match_queue(user_id,joined_at) values('30000000-0000-4000-8000-000000000001','1970-01-01');
set local role authenticated;
do $test$
declare thread uuid; s jsonb; denied boolean:=false;
begin
perform set_config('request.jwt.claim.sub','30000000-0000-4000-8000-000000000001',true);
s:=public.app_state_v2();
if (s->>'admitted')::boolean or not(s->>'queued')::boolean then raise exception 'Offline queue state failed'; end if;
perform set_config('request.jwt.claim.sub','30000000-0000-4000-8000-000000000002',true);
perform public.save_profile_v2('Online B','woman',array['man'],'student');
if not public.enter_room() then raise exception 'Online admission failed'; end if;
thread:=public.find_match();
if thread is null then raise exception 'Offline user was not matched'; end if;
s:=public.app_state_v2();
if not exists(select 1 from jsonb_array_elements(s->'conversations') c where c->>'id'=thread::text and c->>'peer_id'='30000000-0000-4000-8000-000000000001' and c->>'last_matched_at' is not null) then raise exception 'Wrong peer or missing match event'; end if;
perform public.send_message(thread,'Stored message for offline recipient',gen_random_uuid());
perform set_config('request.jwt.claim.sub','30000000-0000-4000-8000-000000000001',true);
if (select count(*) from public.message_page(thread))<>1 then raise exception 'Offline history recovery failed'; end if;
begin perform public.register_push('{"endpoint":"https://example.invalid/push","keys":{"p256dh":"invalid","auth":"invalid"}}'::jsonb); exception when others then if sqlerrm='Unsupported notification provider' then denied:=true; else raise; end if; end;
if not denied then raise exception 'Untrusted notification endpoint accepted'; end if;
end $test$;
reset role;
select 'PASS: explicit offline queue survives without admission; online account matches offline account; message stored and recovered; match event available; unsafe push endpoint rejected; all fixtures rolled back' as result;
rollback;
