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
select array_agg(id) into ids from (select a.id from public.accommodations a where a.type_id=p_type and a.active and not exists(select 1 from public.reservation_accommodations b where b.accommodation_id=a.id and b.blocking and daterange(b.check_in,b.check_out,'[)') && daterange(p_start,p_end,'[)')) order by a.id limit p_rooms for update of a skip locked) available;
if coalesce(cardinality(ids),0)<>p_rooms then raise exception 'Insufficient available rooms'; end if;
total_cost:=rate*(p_end-p_start)*p_rooms;
insert into public.reservations(customer_id,status,total,checkout_token,guest_name,guest_email,guest_phone,guest_count) values(u,'confirmed',total_cost,p_token,trim(p_name),p_email,p_phone,p_guests) returning id into r;
insert into public.reservation_accommodations(reservation_id,accommodation_id,check_in,check_out,nightly_rate) select r,id,p_start,p_end,rate from unnest(ids) id;
insert into public.payments(reservation_id,amount,method,demo,reference) values(r,total_cost,p_method,true,'DEMO-'||r::text);
return r;
end $function$
