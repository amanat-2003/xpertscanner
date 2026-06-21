-- =====================================================================
-- Migration: replace scan_path + folder_name with folder_id (FK)
-- =====================================================================
-- Wipe-and-recreate the scans table. The old schema stored an absolute
-- on-disk path (`scan_path`) and a denormalized folder name; both are
-- replaced by a single `folder_id` foreign key into `folders`.
--
-- Files on disk now live at <appDoc>/file_system/<scan_id>/ (flat layout).
-- Run this in the Supabase SQL editor.
-- =====================================================================

DROP TABLE IF EXISTS public.scans CASCADE;

CREATE TABLE public.scans (
  id                  UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  scan_name           TEXT NOT NULL,
  user_id             UUID NOT NULL REFERENCES public.users(user_id) ON DELETE CASCADE,
  folder_id           UUID REFERENCES public.folders(id) ON DELETE SET NULL,
  no_of_pages         INT NOT NULL DEFAULT 0,
  page_names_in_order TEXT[] NOT NULL DEFAULT '{}'::TEXT[],
  pdf_filename        TEXT,
  password            TEXT,
  created_at          TIMESTAMPTZ DEFAULT now(),
  updated_at          TIMESTAMPTZ DEFAULT now()
);

-- Filter scans by folder cheaply (FolderViewPage hits this on every open).
CREATE INDEX scans_folder_id_idx ON public.scans(folder_id);

-- Per-folder name uniqueness. Two partial indexes because Postgres treats
-- NULLs as distinct in a normal UNIQUE — without the second index, root
-- scans could share names freely.
CREATE UNIQUE INDEX scans_user_folder_name_uq
  ON public.scans(user_id, folder_id, scan_name)
  WHERE folder_id IS NOT NULL;

CREATE UNIQUE INDEX scans_user_root_name_uq
  ON public.scans(user_id, scan_name)
  WHERE folder_id IS NULL;

ALTER TABLE public.scans ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can CRUD own scans" ON public.scans
  FOR ALL USING (auth.uid() = user_id);
