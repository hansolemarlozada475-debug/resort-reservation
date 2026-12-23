create function public.is_resort_admin() returns boolean language sql stable security definer set search_path='' as $$ select exists(select 1 from public.user_roles where user_id=auth.uid() and role in ('administrator','super_administrator')) $$;
revoke all on function public.is_resort_admin() from public,anon;
grant execute on function public.is_resort_admin() to authenticated;
create table public.admin_audit(id bigint generated always as identity primary key,actor uuid not null,action text not null,entity text not null,record_id uuid not null,created_at timestamptz not null default now());
alter table public.admin_audit enable row level security;
revoke all on public.admin_audit from public,anon,authenticated;
grant select on public.admin_audit to authenticated;
create policy admin_audit_read on public.admin_audit for select to authenticated using(public.is_resort_admin());
create policy admin_types_read on public.accommodation_types for select to authenticated using(public.is_resort_admin());
grant select on public.accommodations to authenticated;
create policy admin_units_read on public.accommodations for select to authenticated using(public.is_resort_admin());
create policy admin_reservations_read on public.reservations for select to authenticated using(public.is_resort_admin());
create policy admin_allocations_read on public.reservation_accommodations for select to authenticated using(public.is_resort_admin());
create policy admin_payments_read on public.payments for select to authenticated using(public.is_resort_admin());
create function public.admin_save_accommodation(p_kind text,p_id uuid,p_data jsonb) returns uuid language plpgsql security definer set search_path='' as $$ declare r uuid; begin if not public.is_resort_admin() then raise exception 'Forbidden' using errcode='42501'; end if;
if p_kind='category' then
if p_id is null then insert into public.accommodation_types(name,description,capacity,nightly_rate,published) values(trim(p_data->>'name'),coalesce(p_data->>'description',''),(p_data->>'capacity')::int,(p_data->>'nightly_rate')::numeric,(p_data->>'published')::boolean) returning id into r;
else update public.accommodation_types set name=trim(p_data->>'name'),description=coalesce(p_data->>'description',''),capacity=(p_data->>'capacity')::int,nightly_rate=(p_data->>'nightly_rate')::numeric,published=(p_data->>'published')::boolean where id=p_id returning id into r; end if;
elsif p_kind='unit' then
if p_id is null then insert into public.accommodations(type_id,unit_code,active) values((p_data->>'type_id')::uuid,trim(p_data->>'unit_code'),(p_data->>'active')::boolean) returning id into r;
else perform 1 from public.accommodations where id=p_id for update; if exists(select 1 from public.reservation_accommodations where accommodation_id=p_id and blocking and check_out>(now() at time zone 'Asia/Manila')::date) and exists(select 1 from public.accommodations where id=p_id and (type_id<>(p_data->>'type_id')::uuid or not (p_data->>'active')::boolean)) then raise exception 'Unit has active reservations'; end if; update public.accommodations set type_id=(p_data->>'type_id')::uuid,unit_code=trim(p_data->>'unit_code'),active=(p_data->>'active')::boolean where id=p_id returning id into r; end if;
else raise exception 'Invalid entity'; end if; if r is null then raise exception 'Record not found'; end if; insert into public.admin_audit(actor,action,entity,record_id) values(auth.uid(),case when p_id is null then 'create' else 'update' end,p_kind,r); return r; end $$;
revoke all on function public.admin_save_accommodation(text,uuid,jsonb) from public,anon;
grant execute on function public.admin_save_accommodation(text,uuid,jsonb) to authenticated;