-- Lowcard. Stock only ever changes by writing down an act. The act's id is made on the phone, so an act that's
-- sent again after a lost answer is the same row, and can't count twice.

create table shops (id uuid primary key default gen_random_uuid(), name text not null check (length(btrim(name)) between 1 and 80));
create table people (
  shop_id uuid not null references shops on delete cascade,
  name text not null check (length(btrim(name)) between 1 and 40),
  place integer not null default 0,
  primary key (shop_id, name)
);
create table parts (
  shop_id uuid not null references shops on delete cascade,
  id text not null check (id ~ '^[a-z0-9-]{1,40}$'),
  name text not null check (length(btrim(name)) between 1 and 60),
  size text not null default '' check (length(size) <= 40),
  look text not null default 'tube',
  qty integer not null default 0,
  low integer not null check (low between 0 and 100000),
  lot integer not null check (lot between 1 and 100000),
  supplier text not null check (length(btrim(supplier)) between 1 and 80),
  price integer not null check (price between 0 and 99999999),
  place integer not null default 0,
  primary key (shop_id, id),
  -- Nobody can take what isn't there, however many reach for it at once.
  constraint never_below_nothing check (qty >= 0)
);
create table acts (
  id uuid primary key,
  shop_id uuid not null,
  part text not null,
  kind text not null check (kind in ('take', 'back', 'send', 'arrive')),
  person text not null,
  n integer not null check (n between 0 and 100000 and (n > 0 or kind = 'arrive')),
  of uuid,
  at timestamptz not null,
  user_id uuid not null,
  made_at timestamptz not null default clock_timestamp(),
  foreign key (shop_id, part) references parts (shop_id, id) on delete cascade,
  foreign key (shop_id, person) references people (shop_id, name) on update cascade,
  check ((of is not null) = (kind in ('back', 'arrive')))
);
create unique index put_back_once on acts (of) where kind = 'back';
create unique index arrives_once on acts (of) where kind = 'arrive';
create index on acts (shop_id, made_at desc);
create table orders (
  id uuid primary key references acts on delete cascade,
  shop_id uuid not null,
  part text not null,
  qty integer not null check (qty > 0),
  person text not null,
  at timestamptz not null,
  came integer check (came >= 0),
  came_at timestamptz,
  check ((came is null) = (came_at is null)),
  foreign key (shop_id, part) references parts (shop_id, id) on delete cascade
);
-- A part has one red card, so it can only be at the supplier once.
create unique index one_card_each on orders (shop_id, part) where came_at is null;
create table members (
  user_id uuid primary key references auth.users on delete cascade,
  shop_id uuid not null references shops on delete cascade
);
-- Only a fingerprint of the workshop's code is kept.
create table codes (hash text primary key, shop_id uuid not null references shops on delete cascade);
create table tries (user_id uuid primary key references auth.users on delete cascade, n integer not null default 1, since timestamptz not null default now());

-- What an act does to the shelf. This runs for every act, whichever way it was written.
create function on_the_shelf() returns trigger language plpgsql security definer set search_path = '' as $$
declare t public.acts;
begin
  if new.kind = 'take' then
    update public.parts set qty = qty - new.n where shop_id = new.shop_id and id = new.part;
  elsif new.kind = 'back' then
    select * into t from public.acts where id = new.of and kind = 'take' and shop_id = new.shop_id and part = new.part;
    if t.id is null or t.n <> new.n then raise exception 'gone'; end if;
    update public.parts set qty = qty + new.n where shop_id = new.shop_id and id = new.part;
  elsif new.kind = 'send' then
    insert into public.orders (id, shop_id, part, qty, person, at) values (new.id, new.shop_id, new.part, new.n, new.person, new.at);
  else
    update public.orders set came = new.n, came_at = new.at where id = new.of and shop_id = new.shop_id and part = new.part and came_at is null;
    if not found then raise exception 'gone'; end if;
    update public.parts set qty = qty + new.n where shop_id = new.shop_id and id = new.part;
  end if;
  return null;
end $$;
create trigger on_the_shelf after insert on acts for each row execute function on_the_shelf();
create function written_in_ink() returns trigger language plpgsql set search_path = '' as $$
begin
  if (new.id, new.shop_id, new.part, new.kind, new.n, new.of, new.at) is distinct from (old.id, old.shop_id, old.part, old.kind, old.n, old.of, old.at) then raise exception 'acts are never changed'; end if;
  return new;
end $$;
create trigger written_in_ink before update on acts for each row execute function written_in_ink();

alter table shops enable row level security; alter table people enable row level security; alter table parts enable row level security;
alter table acts enable row level security; alter table orders enable row level security; alter table members enable row level security; alter table codes enable row level security; alter table tries enable row level security;
revoke all on all tables in schema public from anon, authenticated;
grant select on acts to authenticated; -- so phones in the same workshop hear about new ones

create function here() returns uuid language sql stable security definer set search_path = '' as $$ select shop_id from public.members where user_id = (select auth.uid()) $$;
create policy ours on acts for select to authenticated using (shop_id = (select here()));

create function act(a jsonb) returns void language plpgsql security definer set search_path = '' as $$
declare s uuid := public.here(); broke text; new_id uuid := (a ->> 'id')::uuid; old public.acts; k text := a ->> 'kind';
begin
  if s is null then raise exception 'notYours'; end if;
  select * into old from public.acts where id = new_id;
  if old.id is not null then
    if old.shop_id = s then return; end if; -- the same act, sent again
    raise exception 'unknown';
  end if;
  if not exists (select from public.parts p where p.shop_id = s and p.id = a ->> 'part') then raise exception 'gone'; end if;
  if not exists (select from public.people p where p.shop_id = s and p.name = a ->> 'by') then raise exception 'notYours'; end if;
  insert into public.acts (id, shop_id, part, kind, person, n, of, at, user_id)
  values (new_id, s, a ->> 'part', k, a ->> 'by', (a ->> 'n')::integer, (a ->> 'of')::uuid, least((a ->> 'at')::timestamptz, now()), auth.uid());
exception
  when check_violation then
    get stacked diagnostics broke = constraint_name;
    raise exception '%', case broke when 'never_below_nothing' then 'none' else 'unknown' end;
  when unique_violation then
    get stacked diagnostics broke = constraint_name;
    if broke = 'acts_pkey' then return; end if; -- sent twice at the same moment
    raise exception '%', case broke when 'one_card_each' then 'sent' when 'put_back_once' then 'gone' when 'arrives_once' then 'gone' else 'unknown' end;
end $$;

create function my_shop() returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('name', s.name,
    'people', coalesce((select jsonb_agg(p.name order by p.place, p.name) from public.people p where p.shop_id = s.id), '[]'),
    'parts', coalesce((select jsonb_agg(to_jsonb(p) - 'shop_id' - 'place' order by p.place, p.id) from public.parts p where p.shop_id = s.id), '[]'),
    'orders', coalesce((select jsonb_agg(jsonb_build_object('id', o.id, 'part', o.part, 'qty', o.qty, 'by', o.person, 'at', o.at, 'came', o.came, 'came_at', o.came_at) order by o.at desc) from (
      select * from public.orders where shop_id = s.id order by (came_at is null) desc, at desc limit 300) o), '[]'),
    'acts', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'kind', x.kind, 'part', x.part, 'by', x.person, 'at', x.at, 'n', x.n, 'of', x.of) order by x.made_at desc) from (
      select * from public.acts where shop_id = s.id order by made_at desc limit 300) x), '[]'))
  from public.shops s where s.id = public.here()
$$;

create function fingerprint(code text) returns text language sql immutable set search_path = '' as $$ select encode(sha256(convert_to(regexp_replace(lower(code), '[^a-z0-9]', '', 'g'), 'UTF8')), 'hex') $$;
-- Says why not, or nothing when it worked. It doesn't raise, because that would also undo the counting.
-- Five wrong codes, then a quarter of an hour's wait. A new sign-in starts a new count, so the code itself has to be long.
create function join_shop(code text) returns text language plpgsql security definer set search_path = '' as $$
declare s uuid; tried integer;
begin
  if auth.uid() is null then raise exception 'notYours'; end if;
  insert into public.tries as t (user_id) values (auth.uid()) on conflict (user_id) do update set
    n = case when t.since < now() - interval '15 minutes' then 1 else t.n + 1 end,
    since = case when t.since < now() - interval '15 minutes' then now() else t.since end
    returning n into tried;
  if tried > 5 then return 'wait'; end if;
  select shop_id into s from public.codes where hash = public.fingerprint(code);
  if s is null then return 'notYours'; end if;
  delete from public.tries where user_id = auth.uid();
  insert into public.members values (auth.uid(), s) on conflict (user_id) do update set shop_id = excluded.shop_id;
  return null;
end $$;

revoke all on all functions in schema public from public, anon, authenticated;
grant execute on function here, act, my_shop, join_shop to authenticated;
alter publication supabase_realtime add table acts;
