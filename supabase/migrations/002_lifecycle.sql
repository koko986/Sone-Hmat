create function public.import_roster(p_rows jsonb) returns integer language plpgsql security definer set search_path=public,auth as $$
declare item jsonb; n integer:=0;
begin
 if not public.is_organizer() then raise exception 'Organizer only'; end if;
 if jsonb_typeof(p_rows)<>'array' or jsonb_array_length(p_rows)>1000 then raise exception 'Invalid roster batch'; end if;
 for item in select value from jsonb_array_elements(p_rows) loop
   if nullif(trim(item->>'registration_number'),'') is null then raise exception 'Missing registration number'; end if;
   insert into public.roster(registration_number,student_name,batch) values(trim(item->>'registration_number'),nullif(trim(item->>'student_name'),''),nullif(trim(item->>'batch'),''))
   on conflict(registration_number) do update set student_name=excluded.student_name,batch=excluded.batch;
   n:=n+1;
 end loop;
 return n;
end$$;
create function public.delete_my_account() returns void language plpgsql security definer set search_path=public,auth as $$
begin
 if auth.uid() is null then raise exception 'Sign in first'; end if;
 delete from auth.users where id=auth.uid();
end$$;
create function public.cleanup_closed_event() returns void language plpgsql security definer set search_path=public,auth as $$
begin
 if now()<timestamptz '2027-01-28 09:30:00+00' then raise exception 'Too early'; end if;
 delete from auth.users where id in (select id from public.profiles);
 truncate public.reports,public.messages,public.conversations,public.blocks,public.match_queue,public.admissions,public.profiles,public.roster cascade;
end$$;
revoke all on function public.cleanup_closed_event() from public,anon,authenticated;
revoke all on function public.import_roster(jsonb) from public,anon;
revoke all on function public.delete_my_account() from public,anon;
grant execute on function public.import_roster(jsonb),public.delete_my_account() to authenticated;
