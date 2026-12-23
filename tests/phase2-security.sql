begin;
do $$ declare a uuid; r uuid; begin
select id into a from public.accommodations limit 1;
if a is null then raise exception 'No units'; end if;
if not exists(select 1 from pg_constraint where conrelid='public.reservation_accommodations'::regclass and contype='x') then raise exception 'Missing exclusion constraint'; end if;
if exists(select 1 from public.check_availability(current_date+2,current_date+1,2)) then raise exception 'Invalid dates accepted'; end if;
if exists(select 1 from public.check_availability(current_date+2,current_date+3,999)) then raise exception 'Invalid capacity accepted'; end if;
if has_function_privilege('anon','public.book_demo_multi(uuid,date,date,integer,integer,text,uuid,text,text,text)','execute') then raise exception 'Anonymous booking allowed'; end if;
if public.my_receipt_details(gen_random_uuid()) is not null then raise exception 'Unexpected receipt'; end if;
end $$;
rollback;