create function public.reject_late_signup() returns trigger language plpgsql security definer set search_path=public,auth as $$
begin
 if now() >= timestamptz '2027-01-28 09:30:00+00' then raise exception 'Sone Hmat signup has closed'; end if;
 return new;
end$$;
create trigger sone_hmat_signup_close before insert on auth.users for each row execute function public.reject_late_signup();
revoke all on function public.reject_late_signup() from public,anon,authenticated;
