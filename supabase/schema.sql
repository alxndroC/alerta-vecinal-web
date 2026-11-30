-- ===== TABLAS =====
create table public.perfiles (
  id uuid primary key references auth.users(id) on delete cascade,
  nombre text,
  rol text not null default 'ciudadano' check (rol in ('ciudadano','operador','admin')),
  creado_en timestamptz not null default now()
);

create table public.categorias (
  id smallint generated always as identity primary key,
  codigo text not null unique,
  nombre text not null
);

create table public.estados (
  id smallint primary key,
  codigo text not null unique,
  nombre text not null
);

create table public.incidencias (
  id bigint generated always as identity primary key,
  titulo text not null check (char_length(titulo) between 3 and 120),
  descripcion text not null default '' check (char_length(descripcion) <= 1000),
  categoria_id smallint not null references public.categorias(id),
  estado_id smallint not null default 1 references public.estados(id),
  direccion text,
  lat double precision not null check (lat between 8.2 and 11.9),
  lng double precision not null check (lng between -73.4 and -70.6),
  usuario_id uuid references auth.users(id) on delete set null,
  moderacion text not null default 'en_revision'
    check (moderacion in ('en_revision','aprobada','rechazada')),
  motivo_rechazo text check (motivo_rechazo is null or char_length(motivo_rechazo) <= 300),
  moderado_en timestamptz,
  creado_en timestamptz not null default now(),
  actualizado_en timestamptz not null default now()
);

create table public.incidencia_fotos (
  id bigint generated always as identity primary key,
  incidencia_id bigint not null references public.incidencias(id) on delete cascade,
  ruta text not null,
  url text not null,
  creado_en timestamptz not null default now()
);

create table public.historial_estados (
  id bigint generated always as identity primary key,
  incidencia_id bigint not null references public.incidencias(id) on delete cascade,
  estado_id smallint not null references public.estados(id),
  usuario_id uuid references auth.users(id) on delete set null,
  nota text,
  creado_en timestamptz not null default now()
);

create table public.apoyos (
  incidencia_id bigint not null references public.incidencias(id) on delete cascade,
  usuario_id uuid not null references auth.users(id) on delete cascade,
  creado_en timestamptz not null default now(),
  primary key (incidencia_id, usuario_id)
);

create index on public.incidencias (usuario_id);
create index on public.incidencias (moderacion);
create index on public.incidencia_fotos (incidencia_id);
create index on public.historial_estados (incidencia_id);

-- ===== FUNCIONES =====
create or replace function public.es_operador() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from perfiles where id = auth.uid() and rol in ('operador','admin'))
$$;

create or replace function public.fn_perfil_nuevo() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into perfiles (id, nombre)
  values (new.id, left(coalesce(
    nullif(trim(concat_ws(' ', new.raw_user_meta_data->>'nombre', new.raw_user_meta_data->>'apellido')), ''),
    split_part(new.email, '@', 1)), 80))
  on conflict do nothing;
  return new;
end $$;

create or replace function public.fn_historial_estado() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' or new.estado_id is distinct from old.estado_id then
    insert into historial_estados (incidencia_id, estado_id, usuario_id)
    values (new.id, new.estado_id, auth.uid());
  end if;
  return new;
end $$;

create or replace function public.fn_touch() returns trigger
language plpgsql as $$
begin new.actualizado_en := now(); return new; end $$;

create or replace function public.limitar_incidencias() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if (select count(*) from incidencias
      where usuario_id = new.usuario_id and creado_en > now() - interval '1 day') >= 10 then
    raise exception 'Límite diario de reportes alcanzado';
  end if;
  new.creado_en := now();
  new.estado_id := 1;
  new.moderacion := case when es_operador() then 'aprobada' else 'en_revision' end;
  new.motivo_rechazo := null;
  new.moderado_en := null;
  return new;
end $$;

create or replace function public.limitar_fotos() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if (select count(*) from incidencia_fotos where incidencia_id = new.incidencia_id) >= 4 then
    raise exception 'Máximo 4 fotos por incidencia';
  end if;
  return new;
end $$;

create or replace function public.fn_moderacion() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.moderacion is distinct from old.moderacion then
    if new.moderacion = 'rechazada'
       and char_length(trim(coalesce(new.motivo_rechazo, ''))) < 5 then
      raise exception 'Indica el motivo del rechazo (mínimo 5 caracteres)';
    end if;
    if new.moderacion <> 'rechazada' then new.motivo_rechazo := null; end if;
    new.moderado_en := now();
  end if;
  return new;
end $$;

-- ===== TRIGGERS =====
create trigger trg_perfil_nuevo after insert on auth.users
  for each row execute function public.fn_perfil_nuevo();
create trigger trg_limitar_incidencias before insert on public.incidencias
  for each row execute function public.limitar_incidencias();
create trigger trg_touch before update on public.incidencias
  for each row execute function public.fn_touch();
create trigger trg_moderacion before update on public.incidencias
  for each row execute function public.fn_moderacion();
create trigger trg_historial after insert or update on public.incidencias
  for each row execute function public.fn_historial_estado();
create trigger trg_limitar_fotos before insert on public.incidencia_fotos
  for each row execute function public.limitar_fotos();

-- ===== SEGURIDAD (RLS) =====
alter table public.perfiles enable row level security;
alter table public.categorias enable row level security;
alter table public.estados enable row level security;
alter table public.incidencias enable row level security;
alter table public.incidencia_fotos enable row level security;
alter table public.historial_estados enable row level security;
alter table public.apoyos enable row level security;

create policy "ver perfil propio" on public.perfiles for select to public
  using (id = auth.uid() or es_operador());
create policy "ver categorias" on public.categorias for select to public using (true);
create policy "ver estados" on public.estados for select to public using (true);

create policy "ver incidencias" on public.incidencias for select to public
  using (moderacion = 'aprobada' or usuario_id = auth.uid() or es_operador());
create policy "crear incidencia" on public.incidencias for insert to authenticated
  with check (usuario_id = auth.uid() and estado_id = 1);
create policy "operador actualiza" on public.incidencias for update to authenticated
  using (es_operador()) with check (es_operador());
create policy "borrar incidencia" on public.incidencias for delete to authenticated
  using (es_operador() or (usuario_id = auth.uid() and estado_id = 1));

create policy "ver fotos" on public.incidencia_fotos for select to public
  using (exists (select 1 from incidencias i where i.id = incidencia_id));
create policy "adjuntar fotos" on public.incidencia_fotos for insert to authenticated
  with check (
    exists (select 1 from incidencias i where i.id = incidencia_id and i.usuario_id = auth.uid())
    and split_part(ruta, '/', 1) = auth.uid()::text
    and url like 'https://%/storage/v1/object/public/fotos-incidencias/%');
create policy "borrar fotos" on public.incidencia_fotos for delete to authenticated
  using (exists (select 1 from incidencias i
    where i.id = incidencia_id and (i.usuario_id = auth.uid() or es_operador())));

create policy "ver historial" on public.historial_estados for select to public
  using (exists (select 1 from incidencias i where i.id = incidencia_id));

create policy "ver apoyos" on public.apoyos for select to public using (true);
create policy "dar apoyo" on public.apoyos for insert to authenticated
  with check (usuario_id = auth.uid() and exists (
    select 1 from incidencias i where i.id = incidencia_id and i.moderacion = 'aprobada'));
create policy "quitar apoyo" on public.apoyos for delete to authenticated
  using (usuario_id = auth.uid());

-- ===== VISTA =====
create or replace view public.incidencias_vista with (security_invoker = true) as
 select i.id,
    i.titulo as title,
    i.descripcion as descr,
    c.codigo as cat,
    c.nombre as cat_nombre,
    e.codigo as st,
    e.nombre as st_nombre,
    i.direccion as par,
    i.lat,
    i.lng,
    (i.creado_en at time zone 'America/Caracas')::date::text as date,
    i.usuario_id as user_id,
    coalesce((select jsonb_agg(f.url order by f.id)
              from incidencia_fotos f where f.incidencia_id = i.id), '[]'::jsonb) as fotos,
    i.creado_en,
    i.moderacion,
    i.motivo_rechazo,
    i.moderado_en
   from incidencias i
     join categorias c on c.id = i.categoria_id
     join estados e on e.id = i.estado_id;

-- ===== DATOS BASE =====
insert into public.estados (id, codigo, nombre) values
  (1, 'pendiente', 'Pendiente'),
  (2, 'proceso', 'En proceso'),
  (3, 'resuelto', 'Resuelto');

insert into public.categorias (codigo, nombre) values
  ('agua', 'Agua y Saneamiento'),
  ('electrico', 'Falla Eléctrica'),
  ('gas', 'Falla de Gas'),
  ('residuos', 'Aseo Urbano'),
  ('alumbrado', 'Alumbrado Público'),
  ('vialidad', 'Vialidad / Baches');

-- ===== STORAGE (fotos) =====
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('fotos-incidencias', 'fotos-incidencias', true, 5242880,
        array['image/jpeg','image/png','image/webp'])
on conflict (id) do nothing;

create policy "fotos subir" on storage.objects for insert to authenticated
  with check (bucket_id = 'fotos-incidencias'
    and (storage.foldername(name))[1] = auth.uid()::text);
create policy "fotos borrar propias" on storage.objects for delete to authenticated
  using (bucket_id = 'fotos-incidencias'
    and (storage.foldername(name))[1] = auth.uid()::text);
create policy "fotos borrar operador" on storage.objects for delete to authenticated
  using (bucket_id = 'fotos-incidencias' and es_operador());