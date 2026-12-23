-- Azure Paradise Resort: REPRODUCIBLE FICTIONAL HISTORICAL DATA
-- This script mirrors the synthetic dataset installed in Supabase on 2026-12-23.
-- Run only in the explicitly authorized resort project.
-- All rows are fictional demo data. This DOES NOT create Supabase Auth login users.
-- No writes to public.reservations, public.payments, or auth.users.
-- Source years: 2024, 2025, 2026.
create schema if not exists demo_history;
revoke all on schema demo_history from public,anon,authenticated;

create table if not exists demo_history.customers (
 id integer primary key, full_name text not null, email text not null unique,
 member_since date not null, synthetic boolean not null default true check(synthetic)
);
create table if not exists demo_history.staff_accounts (
 id integer primary key, full_name text not null, email text not null unique,
 role text not null check(role in ('receptionist','cashier','housekeeping','maintenance','manager','administrator')),
 joined_on date not null, synthetic boolean not null default true check(synthetic)
);
create table if not exists demo_history.stays (
 id bigint generated always as identity primary key,
 customer_id integer not null references demo_history.customers(id),
 accommodation_id uuid not null references public.accommodations(id),
 check_in date not null, check_out date not null,
 status text not null check(status in ('completed','cancelled','no_show')),
 nightly_rate numeric(12,2) not null check(nightly_rate>=0),
 total numeric(12,2) not null check(total>=0),
 synthetic boolean not null default true check(synthetic),
 check(check_out>check_in),unique(accommodation_id,check_in)
);
create table if not exists demo_history.payments (
 id bigint generated always as identity primary key,
 stay_id bigint not null unique references demo_history.stays(id),
 method text not null check(method in ('gcash','maya','card','cash','bank_transfer')),
 amount numeric(12,2) not null check(amount>=0),
 paid_at timestamptz not null,
 synthetic boolean not null default true check(synthetic)
);
create table if not exists demo_history.pos_sales (
 id bigint generated always as identity primary key,
 customer_id integer not null references demo_history.customers(id),
 category text not null check(category in ('Dining','Spa','Activities','Merchandise')),
 sold_at timestamptz not null, amount numeric(12,2) not null check(amount>0),
 synthetic boolean not null default true check(synthetic)
);
create table if not exists demo_history.expenses (
 id bigint generated always as identity primary key,
 category text not null check(category in ('Utilities','Payroll','Supplies','Maintenance','Marketing')),
 incurred_at date not null, amount numeric(12,2) not null check(amount>0),
 synthetic boolean not null default true check(synthetic)
);
alter table demo_history.customers enable row level security;
alter table demo_history.staff_accounts enable row level security;
alter table demo_history.stays enable row level security;
alter table demo_history.payments enable row level security;
alter table demo_history.pos_sales enable row level security;
alter table demo_history.expenses enable row level security;
revoke all on all tables in schema demo_history from public,anon,authenticated;
comment on schema demo_history is 'Fictional historical analytics records; not real customers, accounts, reservations, or financial revenue.';

insert into demo_history.customers(id,full_name,email,member_since)
select i,'Demo Guest '||lpad(i::text,3,'0'),
'demo-guest-'||lpad(i::text,3,'0')||'@example.invalid',date '2023-12-01'+(i%365)
from generate_series(1,200) i on conflict(id) do nothing;

insert into demo_history.staff_accounts(id,full_name,email,role,joined_on)
select i,'Demo Staff '||lpad(i::text,2,'0'),
'staff-'||lpad(i::text,2,'0')||'@example.invalid',
(array['receptionist','cashier','housekeeping','maintenance','manager','administrator'])[((i-1)%6)+1],
date '2024-01-01'+(i*19)
from generate_series(1,12) i on conflict(id) do nothing;

with units as (
 select a.id,t.nightly_rate,row_number() over(order by a.unit_code) rn
 from public.accommodations a join public.accommodation_types t on t.id=a.type_id
), series as (
 select i,((i-1)%40)+1 unit_no,date '2024-01-01'+(((i-1)/40)*28) arrival,
 1+(i%4) nights,
 case when i%17=0 then 'cancelled' when i%29=0 then 'no_show' else 'completed' end state
 from generate_series(1,1500) i
)
insert into demo_history.stays(customer_id,accommodation_id,check_in,check_out,status,nightly_rate,total)
select (s.i%200)+1,u.id,s.arrival,s.arrival+s.nights,s.state,u.nightly_rate,
case when s.state='completed' then round(u.nightly_rate*s.nights*
(case when extract(month from s.arrival) in (4,5,12) then 1.18 else 1 end),2) else 0 end
from series s join units u on u.rn=s.unit_no on conflict(accommodation_id,check_in) do nothing;

insert into demo_history.payments(stay_id,method,amount,paid_at)
select s.id,(array['gcash','maya','card','cash','bank_transfer'])[(s.id%5)::int+1],
s.total,(s.check_out::timestamp+time '11:00') at time zone 'Asia/Manila'
from demo_history.stays s where s.status='completed'
and not exists(select 1 from demo_history.payments p where p.stay_id=s.id);

insert into demo_history.pos_sales(customer_id,category,sold_at,amount)
select (i%200)+1,(array['Dining','Spa','Activities','Merchandise'])[(i%4)+1],
((date '2024-01-01'+((i*103)%1050))::timestamp+time '12:00') at time zone 'Asia/Manila',
(180+(i*47)%3600)::numeric(12,2)
from generate_series(1,1000) i
where not exists(select 1 from demo_history.pos_sales);

insert into demo_history.expenses(category,incurred_at,amount)
select (array['Utilities','Payroll','Supplies','Maintenance','Marketing'])[(i%5)+1],
date '2024-01-01'+((i*53)%1050),
(1000+(i*137)%60000)::numeric(12,2)
from generate_series(1,300) i
where not exists(select 1 from demo_history.expenses);
