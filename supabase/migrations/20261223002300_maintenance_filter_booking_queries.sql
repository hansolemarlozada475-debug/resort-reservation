CREATE OR REPLACE FUNCTION public.admin_create_reservation(p_customer uuid, p_room uuid, p_start date, p_end date, p_guests integer, p_name text, p_phone text, p_token uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$ declare r uuid; rate numeric; cap int; begin if not public.is_resort_admin() then raise exception 'Forbidden' using errcode='42501'; end if; if p_token is null or p_start is null or p_end is null or p_start<(now() at time zone 'Asia/Manila')::date or p_end<=p_start or p_end-p_start>30 or p_guests is null or p_guests<1 or coalesce(length(trim(p_name)),0) not between 1 and 120 or coalesce(length(p_phone),0) not between 1 and 40 then raise exception 'Invalid booking'; end if; if not exists(select 1 from public.user_roles where user_id=p_customer and role='customer') then raise exception 'Registered customer required'; end if; perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_token::text,0)); select id into r from public.reservations where checkout_token=p_token and customer_id=p_customer; if found then return r; end if; select t.nightly_rate,t.capacity into rate,cap from public.accommodations a join public.accommodation_types t on t.id=a.type_id where a.id=p_room and a.active and not a.maintenance_blocked for update of a; if not found or p_guests>cap then raise exception 'Room unavailable or capacity exceeded'; end if; insert into public.reservations(customer_id,status,total,checkout_token,guest_name,guest_phone,guest_count) values(p_customer,'confirmed',rate*(p_end-p_start),p_token,trim(p_name),p_phone,p_guests) returning id into r; insert into public.reservation_accommodations(reservation_id,accommodation_id,check_in,check_out,nightly_rate,blocking) values(r,p_room,p_start,p_end,rate,true); insert into public.admin_audit(actor,action,entity,record_id) values(auth.uid(),'create','reservation',r); return r; end $function$
;
CREATE OR REPLACE FUNCTION public.admin_reassign_room(p_allocation uuid, p_room uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$ declare a public.reservation_accommodations%rowtype; s text; old_type uuid; new_type uuid; begin if not public.is_resort_admin() then raise exception 'Forbidden' using errcode='42501'; end if; select * into a from public.reservation_accommodations where id=p_allocation for update; if not found then raise exception 'Allocation missing'; end if; select status into s from public.reservations where id=a.reservation_id for update; if s not in ('confirmed','pending','awaiting_payment') or not a.blocking then raise exception 'Reservation cannot be reassigned'; end if; select type_id into old_type from public.accommodations where id=a.accommodation_id; select type_id into new_type from public.accommodations where id=p_room and active and not maintenance_blocked for update; if not found or new_type<>old_type then raise exception 'Select an active room of the same category'; end if; update public.reservation_accommodations set accommodation_id=p_room where id=p_allocation; insert into public.admin_audit(actor,action,entity,record_id) values(auth.uid(),'reassign','reservation',a.reservation_id); end $function$
;
CREATE OR REPLACE FUNCTION public.book_demo(p_type uuid, p_start date, p_end date, p_guests integer, p_method text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$ declare u uuid:=auth.uid(); a uuid; r uuid; rate numeric; total_cost numeric; begin if u is null or not exists(select 1 from public.user_roles where user_id=u and role='customer') then raise exception 'Customer login required'; end if; if p_start is null or p_end is null or p_guests is null or p_method is null or p_start<(now() at time zone 'Asia/Manila')::date or p_end<=p_start or p_end-p_start>30 or p_guests<1 or p_method not in ('gcash','maya','card') then raise exception 'Invalid booking'; end if; select t.nightly_rate into rate from public.accommodation_types t where t.id=p_type and t.published and t.capacity>=p_guests; if not found then raise exception 'Invalid accommodation'; end if; select x.id into a from public.accommodations x where x.type_id=p_type and x.active and not exists(select 1 from public.reservation_accommodations b where b.accommodation_id=x.id and b.blocking and daterange(b.check_in,b.check_out,'[)') && daterange(p_start,p_end,'[)')) order by x.id limit 1 for update of x skip locked; if a is null then raise exception 'No available unit'; end if; total_cost:=rate*(p_end-p_start); insert into public.reservations(customer_id,status,total) values(u,'confirmed',total_cost) returning id into r; insert into public.reservation_accommodations(reservation_id,accommodation_id,check_in,check_out,nightly_rate) values(r,a,p_start,p_end,rate); insert into public.payments(reservation_id,amount,method,demo,reference) values(r,total_cost,p_method,true,'DEMO-'||r::text); return r; end $function$
;
CREATE OR REPLACE FUNCTION public.book_demo_multi(p_type uuid, p_start date, p_end date, p_guests integer, p_rooms integer, p_method text, p_token uuid, p_name text, p_email text, p_phone text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare u uuid:=auth.uid(); r uuid; ids uuid[]; rate numeric; cap int; total_cost numeric;
begin
if u is null or not exists(select 1 from public.user_roles where user_id=u and role='customer') then raise exception 'Customer login required'; end if;
if p_token is null or p_start is null or p_end is null or p_rooms is null or p_guests is null or p_method is null or p_start<(now() at time zone 'Asia/Manila')::date or p_end<=p_start or p_end-p_start>30 or p_rooms not between 1 and 4 or p_guests< p_rooms or p_method not in ('gcash','maya','card') or coalesce(length(trim(p_name)),0) not between 1 and 120 or coalesce(length(p_email),0) not between 3 and 254 or position('@' in p_email)=0 or coalesce(length(p_phone),0) not between 1 and 40 then raise exception 'Invalid checkout'; end if;
perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(u::text||p_token::text,0));
select id into r from public.reservations where checkout_token=p_token and customer_id=u;
if found then return r; end if;
select nightly_rate,capacity into rate,cap from public.accommodation_types where id=p_type and published;
if not found or p_guests>cap*p_rooms then raise exception 'Invalid accommodation capacity'; end if;
select array_agg(id) into ids from (select a.id from public.accommodations a where a.type_id=p_type and a.active and not a.maintenance_blocked and not exists(select 1 from public.reservation_accommodations b where b.accommodation_id=a.id and b.blocking and daterange(b.check_in,b.check_out,'[)') && daterange(p_start,p_end,'[)')) order by a.id limit p_rooms for update of a skip locked) available;
if coalesce(cardinality(ids),0)<>p_rooms then raise exception 'Insufficient available rooms'; end if;
total_cost:=rate*(p_end-p_start)*p_rooms;
insert into public.reservations(customer_id,status,total,checkout_token,guest_name,guest_email,guest_phone,guest_count) values(u,'confirmed',total_cost,p_token,trim(p_name),p_email,p_phone,p_guests) returning id into r;
insert into public.reservation_accommodations(reservation_id,accommodation_id,check_in,check_out,nightly_rate) select r,id,p_start,p_end,rate from unnest(ids) id;
insert into public.payments(reservation_id,amount,method,demo,reference) values(r,total_cost,p_method,true,'DEMO-'||r::text);
return r;
end $function$
;
CREATE OR REPLACE FUNCTION public.check_availability(p_start date, p_end date, p_guests integer)
 RETURNS TABLE(type_id uuid, name text, nightly_rate numeric, available_units bigint)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$ select t.id,t.name,t.nightly_rate,count(a.id) from public.accommodation_types t join public.accommodations a on a.type_id=t.id and a.active and not a.maintenance_blocked where t.published and p_start >= (now() at time zone 'Asia/Manila')::date and p_end>p_start and p_end-p_start<=30 and p_guests between 1 and t.capacity and not exists(select 1 from public.reservation_accommodations b where b.accommodation_id=a.id and b.blocking and daterange(b.check_in,b.check_out,'[)') && daterange(p_start,p_end,'[)')) group by t.id,t.name,t.nightly_rate $function$
;