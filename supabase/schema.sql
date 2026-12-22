-- Control de deudas de cerveza (v1). Ejecutar una vez en Supabase > SQL Editor.

-- 1. Cervezas y precios de venta
create table public.cervezas (
  id               uuid primary key default gen_random_uuid(),
  owner_id         uuid not null default auth.uid() references auth.users(id),
  nombre           text not null,
  botellas_por_caja int not null default 12 check (botellas_por_caja > 0),
  precio_botella   numeric(10,2) not null check (precio_botella >= 0),
  precio_caja      numeric(10,2) not null check (precio_caja >= 0),
  activa           boolean not null default true,
  unique (id, owner_id)
);

-- 2. Personas
create table public.personas (
  id         uuid primary key default gen_random_uuid(),
  owner_id   uuid not null default auth.uid() references auth.users(id),
  nombre     text not null,
  celular    text check (celular ~ '^9[0-9]{8}$'),  -- celular peruano, sin +51
  notas      text,
  creado_en  timestamptz not null default now(),
  unique (id, owner_id)
);

-- 3. Consumos (lo que se debe). El precio queda congelado el día del consumo.
create table public.consumos (
  id                uuid primary key default gen_random_uuid(),
  owner_id          uuid not null default auth.uid() references auth.users(id),
  persona_id        uuid not null,
  cerveza_id        uuid not null,
  fecha             date not null default ((now() at time zone 'America/Lima')::date),
  unidad            text not null check (unidad in ('botella','caja')),
  cantidad          int  not null check (cantidad > 0),
  precio_unitario   numeric(10,2) not null check (precio_unitario >= 0),
  botellas_por_caja int not null,
  total             numeric(12,2) generated always as (cantidad * precio_unitario) stored,
  anulado           boolean not null default false,  -- anular en vez de borrar
  creado_en         timestamptz not null default now(),
  foreign key (persona_id, owner_id) references public.personas (id, owner_id),
  foreign key (cerveza_id, owner_id) references public.cervezas (id, owner_id)
);

-- 4. Pagos (permite abonos parciales)
create table public.pagos (
  id         uuid primary key default gen_random_uuid(),
  owner_id   uuid not null default auth.uid() references auth.users(id),
  persona_id uuid not null,
  fecha      date not null default ((now() at time zone 'America/Lima')::date),
  monto      numeric(10,2) not null check (monto > 0),
  metodo     text not null default 'efectivo' check (metodo in ('efectivo','yape','plin','otro')),
  anulado    boolean not null default false,
  creado_en  timestamptz not null default now(),
  foreign key (persona_id, owner_id) references public.personas (id, owner_id)
);

-- 5. Envases: cantidad positiva = se llevó, negativa = devolvió
create table public.envases (
  id         uuid primary key default gen_random_uuid(),
  owner_id   uuid not null default auth.uid() references auth.users(id),
  persona_id uuid not null,
  fecha      date not null default ((now() at time zone 'America/Lima')::date),
  tipo       text not null check (tipo in ('botella','caja')),
  cantidad   int not null check (cantidad <> 0),
  creado_en  timestamptz not null default now(),
  foreign key (persona_id, owner_id) references public.personas (id, owner_id)
);

create index on public.consumos (persona_id, fecha);
create index on public.pagos (persona_id);
create index on public.envases (persona_id);

-- Copia el precio vigente al registrar un consumo
create function public.fijar_precio() returns trigger
language plpgsql set search_path = '' as $$
declare c public.cervezas;
begin
  select * into c from public.cervezas where id = new.cerveza_id;
  if not found then
    raise exception 'Cerveza no encontrada';
  end if;
  new.botellas_por_caja := c.botellas_por_caja;
  if new.precio_unitario is null then  -- se puede enviar un precio especial
    new.precio_unitario := case new.unidad when 'caja' then c.precio_caja else c.precio_botella end;
  end if;
  return new;
end $$;

create trigger consumos_precio before insert on public.consumos
for each row execute function public.fijar_precio();

-- Seguridad: cada usuario solo ve y modifica lo suyo
do $$
declare t text;
begin
  foreach t in array array['cervezas','personas','consumos','pagos','envases'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('create policy propio on public.%I for all to authenticated
                    using (owner_id = (select auth.uid()))
                    with check (owner_id = (select auth.uid()))', t);
    execute format('grant select, insert, update on public.%I to authenticated', t);
  end loop;
end $$;

-- Vista: saldo por persona (pantalla principal)
create view public.v_saldos with (security_invoker = true) as
select p.id as persona_id, p.nombre, p.celular,
       coalesce(c.total, 0)                            as consumido,
       coalesce(g.total, 0)                            as pagado,
       coalesce(c.total, 0) - coalesce(g.total, 0)     as deuda,  -- negativa = saldo a favor
       coalesce(e.botellas, 0)                         as botellas_pendientes,
       coalesce(e.cajas, 0)                            as cajas_pendientes
from public.personas p
left join (select persona_id, sum(total) total from public.consumos
           where not anulado group by persona_id) c on c.persona_id = p.id
left join (select persona_id, sum(monto) total from public.pagos
           where not anulado group by persona_id) g on g.persona_id = p.id
left join (select persona_id,
                  sum(cantidad) filter (where tipo = 'botella') botellas,
                  sum(cantidad) filter (where tipo = 'caja')    cajas
           from public.envases group by persona_id) e on e.persona_id = p.id;

-- Vista: detalle de lo que falta pagar (los abonos cubren primero lo más antiguo)
create view public.v_pendientes with (security_invoker = true) as
with acumulado as (
  select c.*, sum(c.total) over (partition by c.persona_id
                                 order by c.fecha, c.creado_en, c.id) as acum
  from public.consumos c where not c.anulado
), abonado as (
  select persona_id, sum(monto) as total from public.pagos
  where not anulado group by persona_id
)
select a.id as consumo_id, a.persona_id, a.fecha, v.nombre as cerveza,
       a.unidad, a.cantidad, a.precio_unitario, a.total,
       least(a.total, a.acum - coalesce(b.total, 0)) as pendiente
from acumulado a
join public.cervezas v on v.id = a.cerveza_id
left join abonado b on b.persona_id = a.persona_id
where a.acum > coalesce(b.total, 0);

grant select on public.v_saldos, public.v_pendientes to authenticated;
