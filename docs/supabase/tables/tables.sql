create table public.scans (
  id uuid not null default gen_random_uuid (),
  scan_name text not null,
  user_id uuid not null,
  folder_id uuid null,
  no_of_pages integer not null default 0,
  page_names_in_order text[] not null default '{}'::text[],
  pdf_quality_level text null check (pdf_quality_level in ('min', 'low', 'high', 'max')),
  created_at timestamp with time zone null default now(),
  updated_at timestamp with time zone null default now(),
  password text null,
  constraint scans_pkey primary key (id),
  constraint scans_folder_id_fkey foreign KEY (folder_id) references folders (id) on delete set null,
  constraint scans_user_id_fkey foreign KEY (user_id) references users (user_id) on delete CASCADE
) TABLESPACE pg_default;

create index IF not exists scans_folder_id_idx on public.scans using btree (folder_id) TABLESPACE pg_default;

create unique INDEX IF not exists scans_user_folder_name_uq on public.scans using btree (user_id, folder_id, scan_name) TABLESPACE pg_default
where
  (folder_id is not null);

create unique INDEX IF not exists scans_user_root_name_uq on public.scans using btree (user_id, scan_name) TABLESPACE pg_default
where
  (folder_id is null);

create table public.folders (
  id uuid not null default gen_random_uuid (),
  folder_name text not null,
  user_id uuid not null,
  created_at timestamp with time zone null default now(),
  constraint folders_pkey primary key (id),
  constraint folders_user_id_folder_name_key unique (user_id, folder_name),
  constraint folders_user_id_fkey foreign KEY (user_id) references users (user_id) on delete CASCADE
) TABLESPACE pg_default;

-- Remote feature-flag config. Public-read, no client writes.
create table public.app_config (
  key   text    not null,
  value boolean not null default false,
  constraint app_config_pkey primary key (key)
) tablespace pg_default;

insert into public.app_config (key, value) values ('paywall_enabled', false);

alter table public.app_config enable row level security;

create policy "app_config_public_read"
  on public.app_config for select using (true);

  create table public.signatures (
  id uuid not null default gen_random_uuid (),
  user_id uuid not null,
  full_name text not null,
  initials text null,
  local_company_stamp_path text null,
  local_signature_image_path text null,
  created_at timestamp with time zone null default now(),
  updated_at timestamp with time zone null default now(),
  constraint signatures_pkey primary key (id),
  constraint signatures_user_id_key unique (user_id),
  constraint signatures_user_id_fkey foreign KEY (user_id) references auth.users (id) on delete CASCADE
) TABLESPACE pg_default;
