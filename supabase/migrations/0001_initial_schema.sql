-- DebtFlow initial schema — Ghana-first, multi-tenant.
-- Amounts are integer pesewas (GHp). Apply to a new Supabase project.

create extension if not exists pgcrypto;

create type public.business_role as enum ('owner', 'manager', 'staff');
create type public.payment_method as enum ('cash', 'momo', 'bank_transfer', 'card', 'other');

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text,
  phone text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.businesses (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(trim(name)) between 2 and 120),
  phone text,
  email text,
  address text,
  city text,
  country_code char(2) not null default 'GH' check (country_code = 'GH'),
  currency_code char(3) not null default 'GHS' check (currency_code = 'GHS'),
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.business_members (
  business_id uuid not null references public.businesses(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role public.business_role not null default 'staff',
  joined_at timestamptz not null default now(),
  primary key (business_id, user_id)
);

create table public.customers (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  full_name text not null check (char_length(trim(full_name)) between 1 and 160),
  phone text,
  notes text,
  is_archived boolean not null default false,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (business_id, id)
);
create index customers_business_name_idx on public.customers (business_id, lower(full_name));

create table public.debts (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  customer_id uuid not null,
  description text not null,
  original_amount_pesewas bigint not null check (original_amount_pesewas > 0),
  due_date date,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  unique (business_id, id),
  constraint debts_customer_same_business_fk foreign key (business_id, customer_id)
    references public.customers (business_id, id)
);
create index debts_business_due_idx on public.debts (business_id, due_date);

create table public.payments (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  customer_id uuid not null,
  amount_pesewas bigint not null check (amount_pesewas > 0),
  method public.payment_method not null default 'cash',
  reference text,
  notes text,
  received_at timestamptz not null default now(),
  recorded_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  unique (business_id, id),
  constraint payments_customer_same_business_fk foreign key (business_id, customer_id)
    references public.customers (business_id, id)
);
create index payments_business_received_idx on public.payments (business_id, received_at desc);

create table public.payment_allocations (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  payment_id uuid not null,
  debt_id uuid not null,
  amount_pesewas bigint not null check (amount_pesewas > 0),
  created_at timestamptz not null default now(),
  constraint allocations_payment_same_business_fk foreign key (business_id, payment_id)
    references public.payments (business_id, id),
  constraint allocations_debt_same_business_fk foreign key (business_id, debt_id)
    references public.debts (business_id, id)
);
create index allocations_debt_idx on public.payment_allocations (business_id, debt_id);

create table public.audit_logs (
  id bigint generated always as identity primary key,
  business_id uuid not null references public.businesses(id) on delete cascade,
  actor_user_id uuid references auth.users(id) on delete set null,
  action text not null,
  entity_type text not null,
  entity_id uuid,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
create index audit_logs_business_created_idx on public.audit_logs (business_id, created_at desc);

create or replace function public.is_business_member(target_business_id uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.business_members bm
    where bm.business_id = target_business_id and bm.user_id = (select auth.uid())
  );
$$;
revoke all on function public.is_business_member(uuid) from public;
grant execute on function public.is_business_member(uuid) to authenticated;

-- Atomic onboarding: creates a business and its owner membership together.
create or replace function public.create_business_for_current_user(
  p_name text, p_phone text default null, p_city text default null
) returns uuid
language plpgsql security definer set search_path = ''
as $$
declare new_business_id uuid;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if p_name is null or char_length(trim(p_name)) < 2 or char_length(trim(p_name)) > 120 then
    raise exception 'Business name must be between 2 and 120 characters';
  end if;
  insert into public.businesses(name, phone, city, created_by)
  values (trim(p_name), nullif(trim(p_phone), ''), nullif(trim(p_city), ''), auth.uid())
  returning id into new_business_id;
  insert into public.business_members(business_id, user_id, role)
  values (new_business_id, auth.uid(), 'owner');
  insert into public.audit_logs(business_id, actor_user_id, action, entity_type)
  values (new_business_id, auth.uid(), 'business_created', 'business');
  return new_business_id;
end;
$$;
revoke all on function public.create_business_for_current_user(text,text,text) from public;
grant execute on function public.create_business_for_current_user(text,text,text) to authenticated;

-- Atomic payment recording. p_allocations is an array:
-- [{"debt_id":"uuid","amount_pesewas":1234}, ...]
create or replace function public.record_payment(
  p_business_id uuid,
  p_customer_id uuid,
  p_amount_pesewas bigint,
  p_method public.payment_method,
  p_allocations jsonb,
  p_reference text default null,
  p_notes text default null
) returns uuid
language plpgsql security definer set search_path = ''
as $$
declare
  new_payment_id uuid;
  allocation_total bigint;
  item record;
  debt_customer uuid;
  debt_amount bigint;
  already_allocated bigint;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if not public.is_business_member(p_business_id) then raise exception 'Business access denied'; end if;
  if p_amount_pesewas is null or p_amount_pesewas <= 0 then raise exception 'Payment must be positive'; end if;
  if jsonb_typeof(p_allocations) <> 'array' or jsonb_array_length(p_allocations) = 0 then
    raise exception 'At least one debt allocation is required';
  end if;

  select coalesce(sum((x.amount_pesewas)::bigint), 0) into allocation_total
  from jsonb_to_recordset(p_allocations) as x(debt_id uuid, amount_pesewas bigint);
  if allocation_total <> p_amount_pesewas then
    raise exception 'Allocation total must equal payment amount';
  end if;

  insert into public.payments(business_id, customer_id, amount_pesewas, method, reference, notes, recorded_by)
  values (p_business_id, p_customer_id, p_amount_pesewas, p_method,
          nullif(trim(p_reference), ''), nullif(trim(p_notes), ''), auth.uid())
  returning id into new_payment_id;

  for item in
    select x.debt_id, x.amount_pesewas
    from jsonb_to_recordset(p_allocations) as x(debt_id uuid, amount_pesewas bigint)
  loop
    if item.amount_pesewas is null or item.amount_pesewas <= 0 then
      raise exception 'Allocation amounts must be positive';
    end if;

    select d.customer_id, d.original_amount_pesewas
      into debt_customer, debt_amount
    from public.debts d
    where d.id = item.debt_id and d.business_id = p_business_id
    for update;

    if not found or debt_customer <> p_customer_id then
      raise exception 'Debt does not belong to this customer and business';
    end if;

    select coalesce(sum(pa.amount_pesewas), 0) into already_allocated
    from public.payment_allocations pa
    where pa.business_id = p_business_id and pa.debt_id = item.debt_id;

    if already_allocated + item.amount_pesewas > debt_amount then
      raise exception 'Allocation exceeds outstanding debt';
    end if;

    insert into public.payment_allocations(business_id, payment_id, debt_id, amount_pesewas)
    values (p_business_id, new_payment_id, item.debt_id, item.amount_pesewas);
  end loop;

  insert into public.audit_logs(business_id, actor_user_id, action, entity_type, entity_id, metadata)
  values (p_business_id, auth.uid(), 'payment_recorded', 'payment', new_payment_id,
          jsonb_build_object('amount_pesewas', p_amount_pesewas, 'customer_id', p_customer_id));
  return new_payment_id;
end;
$$;
revoke all on function public.record_payment(uuid,uuid,bigint,public.payment_method,jsonb,text,text) from public;
grant execute on function public.record_payment(uuid,uuid,bigint,public.payment_method,jsonb,text,text) to authenticated;

create or replace view public.debt_balances
with (security_invoker = true) as
select d.id, d.business_id, d.customer_id, d.description, d.original_amount_pesewas,
       d.due_date, d.created_at,
       coalesce(sum(pa.amount_pesewas), 0)::bigint as paid_amount_pesewas,
       (d.original_amount_pesewas - coalesce(sum(pa.amount_pesewas), 0))::bigint as balance_pesewas
from public.debts d
left join public.payment_allocations pa
  on pa.business_id = d.business_id and pa.debt_id = d.id
group by d.id;

-- RLS
alter table public.profiles enable row level security;
create policy "profile_select_own" on public.profiles for select to authenticated using (id = (select auth.uid()));
create policy "profile_insert_own" on public.profiles for insert to authenticated with check (id = (select auth.uid()));
create policy "profile_update_own" on public.profiles for update to authenticated using (id = (select auth.uid())) with check (id = (select auth.uid()));

alter table public.businesses enable row level security;
create policy "business_select_member" on public.businesses for select to authenticated using (public.is_business_member(id));
create policy "business_update_owner" on public.businesses for update to authenticated
using (exists (select 1 from public.business_members bm where bm.business_id = id and bm.user_id = (select auth.uid()) and bm.role = 'owner'))
with check (exists (select 1 from public.business_members bm where bm.business_id = id and bm.user_id = (select auth.uid()) and bm.role = 'owner'));

alter table public.business_members enable row level security;
create policy "membership_select_self_or_owner" on public.business_members for select to authenticated
using (user_id = (select auth.uid()) or exists (
  select 1 from public.business_members own
  where own.business_id = business_members.business_id
    and own.user_id = (select auth.uid()) and own.role = 'owner'
));

alter table public.customers enable row level security;
create policy "customers_select_member" on public.customers for select to authenticated using (public.is_business_member(business_id));
create policy "customers_insert_member" on public.customers for insert to authenticated with check (public.is_business_member(business_id) and created_by = (select auth.uid()));
create policy "customers_update_member" on public.customers for update to authenticated using (public.is_business_member(business_id)) with check (public.is_business_member(business_id));

alter table public.debts enable row level security;
create policy "debts_select_member" on public.debts for select to authenticated using (public.is_business_member(business_id));
create policy "debts_insert_member" on public.debts for insert to authenticated with check (public.is_business_member(business_id) and created_by = (select auth.uid()));
-- Financial rows are intentionally not directly editable/deletable by clients.

alter table public.payments enable row level security;
create policy "payments_select_member" on public.payments for select to authenticated using (public.is_business_member(business_id));

alter table public.payment_allocations enable row level security;
create policy "allocations_select_member" on public.payment_allocations for select to authenticated using (public.is_business_member(business_id));

alter table public.audit_logs enable row level security;
create policy "audit_select_member" on public.audit_logs for select to authenticated using (public.is_business_member(business_id));

-- The client must call the SECURITY DEFINER RPCs for onboarding and payment writes.
