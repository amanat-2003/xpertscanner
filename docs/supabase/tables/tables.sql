create table public.scans (
  id uuid not null default gen_random_uuid (),
  scan_name text not null,
  user_id uuid not null,
  folder_id uuid null,
  no_of_pages integer not null default 0,
  page_names_in_order text[] not null default '{}'::text[],
  pdf_filename text null,
  password text null,
  created_at timestamp with time zone null default now(),
  updated_at timestamp with time zone null default now(),
  constraint scans_pkey primary key (id),
  constraint scans_user_id_fkey foreign KEY (user_id) references users (user_id) on delete CASCADE,
  constraint scans_folder_id_fkey foreign KEY (folder_id) references folders (id) on delete SET NULL
) TABLESPACE pg_default;

create index scans_folder_id_idx on public.scans using btree (folder_id) TABLESPACE pg_default;

create unique index scans_user_folder_name_uq on public.scans using btree (user_id, folder_id, scan_name)
  where (folder_id is not null) TABLESPACE pg_default;

create unique index scans_user_root_name_uq on public.scans using btree (user_id, scan_name)
  where (folder_id is null) TABLESPACE pg_default;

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
