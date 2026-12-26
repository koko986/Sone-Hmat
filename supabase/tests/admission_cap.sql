begin;
do $test$
declare id_value uuid; initial_count integer; allowed integer:=0;
begin
 perform pg_advisory_xact_lock(73828321);
 select count(*) into initial_count from public.admissions where lease_until>now();
 for i in 1..101 loop
  id_value:=gen_random_uuid();
  insert into auth.users(id,email,aud,role,email_confirmed_at) values(id_value,'capacity-'||id_value::text||'@example.invalid','authenticated','authenticated',now());
  insert into public.profiles(id,nickname,gender,wants,participant_type) values(id_value,'Capacity test','nonbinary',array['man','woman','nonbinary'],'outsider');
  perform set_config('request.jwt.claim.sub',id_value::text,true);
  if public.enter_room() then allowed:=allowed+1; end if;
 end loop;
 if allowed<>greatest(0,100-initial_count) then raise exception 'Admission ceiling failed: % accepted with % initially active',allowed,initial_count; end if;
 if (select count(*) from public.admissions where lease_until>now())>100 then raise exception 'Capacity exceeded'; end if;
end $test$;
select 'PASS: admission cap stops at 100 total accounts; 101 synthetic attempts; all test records rolled back. This is an invariant check, not a network load test.' as result;
rollback;
