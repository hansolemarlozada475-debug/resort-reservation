alter table public.reservations add column if not exists checkout_token uuid unique, add column if not exists guest_name text, add column if not exists guest_email text, add column if not exists guest_phone text;
create function public.book_demo_multi(p_type uuid,p_start date,p_end date,p_guests int,p_rooms int,p_method text,p_token uuid,p_name text,p_email text,p_phone text) returns uuid language plpgsql security definer set search_path='' as $$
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
insert into public.reservations(customer_id,status,total,checkout_token,guest_name,guest_email,guest_phone) values(u,'confirmed',total_cost,p_token,trim(p_name),p_email,p_phone) returning id into r;
insert into public.reservation_accommodations(reservation_id,accommodation_id,check_in,check_out,nightly_rate) select r,id,p_start,p_end,rate from unnest(ids) id;
insert into public.payments(reservation_id,amount,method,demo,reference) values(r,total_cost,p_method,true,'DEMO-'||r::text);
return r;
end $$;
revoke all on function public.book_demo_multi(uuid,date,date,int,int,text,uuid,text,text,text) from public,anon;
grant execute on function public.book_demo_multi(uuid,date,date,int,int,text,uuid,text,text,text) to authenticated;
create table public.reservation_requests(id uuid primary key default gen_random_uuid(),reservation_id uuid not null references public.reservations(id),customer_id uuid not null references public.profiles(id),kind text not null check(kind in ('cancel','reschedule')),requested_start date,requested_end date,reason text not null check(length(reason) between 1 and 1000),status text not null default 'pending' check(status in ('pending','approved','rejected')),created_at timestamptz not null default now(),check((kind='cancel' and requested_start is null and requested_end is null) or (kind='reschedule' and requested_start is not null and requested_end>requested_start)));
alter table public.reservation_requests enable row level security;
revoke all on public.reservation_requests from public,anon,authenticated;
grant select on public.reservation_requests to authenticated;
grant insert(reservation_id,customer_id,kind,requested_start,requested_end,reason) on public.reservation_requests to authenticated;
create policy request_own_read on public.reservation_requests for select to authenticated using(customer_id=(select auth.uid()));
create policy request_own_create on public.reservation_requests for insert to authenticated with check(customer_id=(select auth.uid()) and status='pending' and exists(select 1 from public.reservations r where r.id=reservation_id and r.customer_id=(select auth.uid()) and r.status='confirmed'));
create unique index one_pending_request on public.reservation_requests(reservation_id) where status='pending';