---
name: scans folder_id migration
overview: Replace the denormalized `folder_name TEXT` column on `public.scans` with `folder_id UUID` referencing `folders(id) ON DELETE SET NULL`. Existing rows are backfilled by matching `(user_id, folder_name)`. The folder name becomes a join-derived field for display; the on-disk file layout and `scan_path` are unchanged.
todos:
  - id: sql-migration
    content: Add ALTER/UPDATE/DROP migration to docs/supabase/sql_to_run.sql; update tables.sql and setup_instructions.md to new schema
    status: pending
  - id: folder-model
    content: Create lib/features/finder/models/folder_model.dart (id, folderName, userId, createdAt + fromJson)
    status: pending
  - id: scan-model
    content: "Update ScanModel: add folderId field, change fromJson to read folder_id and folders.folder_name, update toInsertJson and copyWith"
    status: pending
  - id: scan-repo
    content: "Update ScanRepository: nested-select fetch, insert/update with folder_id, moveScan accepts FolderModel?"
    status: pending
  - id: finder-repo
    content: "Update FinderRepository: fetchFolders returns List<FolderModel>, createFolder returns FolderModel, delete/rename use folder_id"
    status: pending
  - id: finder-provider
    content: "Update FinderProvider: store List<FolderModel>, expose folders getter, derive folderNames"
    status: pending
  - id: scanner-provider
    content: "Update ScannerProvider: _targetFolder becomes FolderModel?, setTargetFolder/loadExistingScan/saveScan adjustments"
    status: pending
  - id: folder-picker
    content: Update FolderPickerDialog to operate on and return FolderModel?
    status: pending
  - id: edit-scan-page
    content: Update EditScanPage._pickFolder for FolderModel? result; display uses .folderName
    status: pending
  - id: move-scan-page
    content: Update MoveScanPage to use FolderModel? state and pass to library.moveScan
    status: pending
  - id: finder-tab
    content: Update FinderTab._moveScanToFolder to resolve FolderModel by name before calling library.moveScan
    status: pending
  - id: library-provider
    content: Update LibraryProvider.moveScan signature (scan, FolderModel?) and pass-through
    status: pending
isProject: false
---

## Decisions (locked in unless you flag them)

- FK: `ON DELETE SET NULL` (matches current "Keep scans / move to root" path).
- Drop `scans.folder_name` entirely; read folder name via Supabase nested select.
- Orphan scans (no matching folders row) → `folder_id = NULL`, behave as root.
- `scan_path` keeps embedding folder name; on-disk dirs unchanged.
- Introduce a `FolderModel`; UI dialogs/state carry both id and name.

## 1. SQL migration (paste into [docs/supabase/sql_to_run.sql](docs/supabase/sql_to_run.sql))

```sql
-- Add nullable folder_id linked to folders.id
ALTER TABLE public.scans
  ADD COLUMN folder_id UUID NULL
  REFERENCES public.folders(id) ON DELETE SET NULL;

-- Backfill from existing folder_name + user_id pairs
UPDATE public.scans s
SET folder_id = f.id
FROM public.folders f
WHERE s.folder_name IS NOT NULL
  AND s.user_id = f.user_id
  AND s.folder_name = f.folder_name;

CREATE INDEX IF NOT EXISTS scans_folder_id_idx ON public.scans(folder_id);

ALTER TABLE public.scans DROP COLUMN folder_name;
```

Also update [docs/supabase/tables/tables.sql](docs/supabase/tables/tables.sql) and the scans CREATE TABLE block in [docs/setup_instructions.md](docs/setup_instructions.md) to reflect the new schema for fresh installs.

## 2. Data flow after the change

```mermaid
flowchart LR
    FoldersTable[(folders<br/>id, folder_name)]
    ScansTable[(scans<br/>folder_id FK)]
    ScansTable -->|nested select| FoldersTable
    FoldersTable -->|folder_name for UI| ScanModel
    ScansTable -->|folder_id for writes| ScanModel
```

`ScanRepository.fetchScans` uses `.select('*, folders(folder_name)')`; `ScanModel.fromJson` reads `json['folder_id']` and `json['folders']?['folder_name']`.

## 3. New file

- [lib/features/finder/models/folder_model.dart](lib/features/finder/models/folder_model.dart) — minimal model: `id`, `folderName`, `userId`, `createdAt`, with `fromJson`.

## 4. Touched files

- [lib/features/library/models/scan_model.dart](lib/features/library/models/scan_model.dart) — add `folderId` field; `folderName` becomes join-populated; update `fromJson`, `toInsertJson` (send `folder_id`), `copyWith`.
- [lib/features/library/repository/scan_repository.dart](lib/features/library/repository/scan_repository.dart) — `fetchScans` uses nested select; `insertScan`/`updateScan` send `folder_id`; `moveScan(scan, FolderModel?)` signature change; insert re-fetches with join so returned model has `folderName`.
- [lib/features/library/providers/library_provider.dart](lib/features/library/providers/library_provider.dart) — `moveScan(scan, FolderModel?)` passthrough.
- [lib/features/finder/repository/finder_repository.dart](lib/features/finder/repository/finder_repository.dart) — `fetchFolderNames` → `fetchFolders(): Future<List<FolderModel>>`; `createFolder(name)` returns inserted `FolderModel`; `deleteFolder` updates scans by `folder_id`; `renameFolder` looks up `id`, updates folders row + scan_path only (no folder_id update needed).
- [lib/features/finder/providers/finder_provider.dart](lib/features/finder/providers/finder_provider.dart) — `_folders: List<FolderModel>`; expose `folders` getter; keep `folderNames` as derived getter for read-only consumers; `createFolder` returns `FolderModel`.
- [lib/features/scanner/providers/scanner_provider.dart](lib/features/scanner/providers/scanner_provider.dart) — `_targetFolder: FolderModel?`; `setTargetFolder(FolderModel?)`; `loadExistingScan` builds a `FolderModel` from `scan.folderId + scan.folderName` when both are present; `saveScan` writes `folder_id` in the new-scan metadata map and via `copyWith(folderId, folderName)` in the edit path; on-disk paths still use `_targetFolder?.folderName`.
- [lib/features/scanner/views/widgets/folder_picker_dialog.dart](lib/features/scanner/views/widgets/folder_picker_dialog.dart) — `_selected: FolderModel?`; pops with `FolderModel?`; "Create New Folder" uses the model returned by `finder.createFolder`.
- [lib/features/scanner/views/edit_scan_page.dart](lib/features/scanner/views/edit_scan_page.dart) — `_pickFolder` receives `FolderModel?`; folder label reads `.folderName`; drop the "create if missing" fallback (dialog handles creation).
- [lib/features/finder/views/move_scan_page.dart](lib/features/finder/views/move_scan_page.dart) — `_selectedFolder: FolderModel?`; init from `scan.folderId` lookup; call `library.moveScan(scan, model)`.
- [lib/features/finder/views/finder_tab.dart](lib/features/finder/views/finder_tab.dart) — `_moveScanToFolder` looks up `FolderModel` by name in `finder.folders` before passing to `library.moveScan`.

## 5. Files NOT touched (verified safe)

- [lib/features/finder/views/widgets/folder_tile.dart](lib/features/finder/views/widgets/folder_tile.dart) — drag check uses `details.data.folderName != folderName`; still works (folderName is join-populated).
- [lib/features/library/views/widgets/scan_card.dart](lib/features/library/views/widgets/scan_card.dart) — reads `scan.folderName` for display; still works.
- [lib/features/finder/views/folder_view_page.dart](lib/features/finder/views/folder_view_page.dart) — filter `library.scans.where((s) => s.folderName == widget.folderName)` still works; route stays `/folder/:name`.

## 6. Verification checklist

- New scan saved to a folder → row in DB has `folder_id` set, `folder_name` gone; on-disk path under `file_system/<FolderName>/<uuid>/`.
- Edit existing scan (no folder change) → row updated with same `folder_id`.
- Move scan via drag-drop and via Move Scan page → both update `folder_id` + `scan_path`.
- Rename folder → folders row updates, each child scan's `scan_path` updates, no per-scan folder reference update needed.
- Delete folder (Keep scans / move to root) → each scan's `folder_id` becomes NULL.
- Pre-existing rows that previously had `folder_name = 'X'` show up in folder X after backfill.