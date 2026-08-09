-- 1. Add the new column to scan_pages
ALTER TABLE public.scan_pages 
ADD COLUMN IF NOT EXISTS ocr_text_stripped text;

-- 2. Create the function that will strip spaces
CREATE OR REPLACE FUNCTION update_ocr_text_stripped()
RETURNS trigger AS $$
BEGIN
    IF NEW.ocr_text IS NOT NULL THEN
        -- Remove all whitespaces (spaces, tabs, newlines)
        NEW.ocr_text_stripped := regexp_replace(NEW.ocr_text, '\s+', '', 'g');
    ELSE
        NEW.ocr_text_stripped := NULL;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- 3. Create the trigger to run before insert or update
DROP TRIGGER IF EXISTS trg_update_ocr_text_stripped ON public.scan_pages;
CREATE TRIGGER trg_update_ocr_text_stripped
BEFORE INSERT OR UPDATE OF ocr_text
ON public.scan_pages
FOR EACH ROW
EXECUTE FUNCTION update_ocr_text_stripped();

-- 4. Retroactively update existing rows so they are searchable immediately
UPDATE public.scan_pages 
SET ocr_text_stripped = regexp_replace(ocr_text, '\s+', '', 'g')
WHERE ocr_text IS NOT NULL;

-- 5. Create an index on ocr_text_stripped for faster substring matching (requires pg_trgm for LIKE/ILIKE)
CREATE EXTENSION IF NOT EXISTS pg_trgm;
CREATE INDEX IF NOT EXISTS scan_pages_ocr_stripped_trgm_idx 
ON public.scan_pages USING gin (ocr_text_stripped gin_trgm_ops);

-- 6. Create the search RPC function
DROP FUNCTION IF EXISTS search_user_scans(uuid, text, uuid, integer, integer, timestamptz, timestamptz, integer);
CREATE OR REPLACE FUNCTION search_user_scans(
    p_user_id uuid,
    p_query text,
    p_folder_id uuid DEFAULT NULL,
    p_min_pages integer DEFAULT NULL,
    p_max_pages integer DEFAULT NULL,
    p_start_date timestamptz DEFAULT NULL,
    p_end_date timestamptz DEFAULT NULL,
    p_limit integer DEFAULT 100
)
RETURNS TABLE (
    scan_id uuid,
    scan_name text,
    folder_id uuid,
    no_of_pages integer,
    page_names_in_order text[],
    created_at timestamptz,
    updated_at timestamptz,
    password text,
    pdf_quality_level text,
    scan_gd_backup_id text,
    thumbnail_gd_backup_id text,
    last_backed_up_at timestamptz,
    scan_content_updated_at timestamptz,
    pdf_page_size text,
    last_ocr_at timestamptz,
    match_snippet text,
    match_page_number integer
) AS $$
DECLARE
    v_query_no_spaces text;
    v_tsquery tsquery;
BEGIN
    -- Prepare queries
    v_query_no_spaces := regexp_replace(p_query, '\s+', '', 'g');
    -- Plainto_tsquery handles spaces in the original query nicely for exact word matching
    v_tsquery := plainto_tsquery('english', p_query);
    
    RETURN QUERY
    WITH matched_scans AS (
        SELECT 
            s.*,
            -- Determine relevance score
            CASE 
                -- Highest rank: scan name matches exactly or via tsvector
                WHEN s.scan_name ILIKE '%' || p_query || '%' THEN 100
                WHEN to_tsvector('english', s.scan_name) @@ v_tsquery THEN 90
                
                -- High rank: OCR text matches via tsvector
                WHEN p.ocr_text IS NOT NULL AND to_tsvector('english', p.ocr_text) @@ v_tsquery THEN 80
                
                -- Medium rank: Space stripped match
                WHEN p.ocr_text_stripped IS NOT NULL AND p.ocr_text_stripped ILIKE '%' || v_query_no_spaces || '%' THEN 50
                
                ELSE 0
            END as relevance_score,
            
            -- Generate match snippet
            CASE
                WHEN p.ocr_text IS NOT NULL AND to_tsvector('english', p.ocr_text) @@ v_tsquery THEN
                    ts_headline('english', p.ocr_text, v_tsquery, 'StartSel=<b>, StopSel=</b>, MaxWords=15, MinWords=5')
                ELSE NULL
            END as snippet,
            
            -- Extract 1-indexed page number from the array
            CASE
                WHEN p.image_name IS NOT NULL THEN
                    array_position(s.page_names_in_order, p.image_name)
                ELSE NULL
            END as page_number
        FROM 
            public.scans s
        LEFT JOIN 
            public.scan_pages p ON s.id = p.scan_id
        WHERE 
            s.user_id = p_user_id
            -- Filter out empty queries to avoid full table scans, but if query is empty, we just return nothing or everything?
            -- Usually search expects a query. If p_query is empty, maybe we just return filtered list.
            AND (
                p_query = '' OR
                s.scan_name ILIKE '%' || p_query || '%' OR
                to_tsvector('english', s.scan_name) @@ v_tsquery OR
                (p.ocr_text IS NOT NULL AND to_tsvector('english', p.ocr_text) @@ v_tsquery) OR
                (p.ocr_text_stripped IS NOT NULL AND p.ocr_text_stripped ILIKE '%' || v_query_no_spaces || '%')
            )
            -- Apply Filters
            AND (p_folder_id IS NULL OR s.folder_id = p_folder_id)
            AND (p_min_pages IS NULL OR s.no_of_pages >= p_min_pages)
            AND (p_max_pages IS NULL OR s.no_of_pages <= p_max_pages)
            AND (p_start_date IS NULL OR (COALESCE(s.scan_content_updated_at, s.created_at) >= p_start_date))
            AND (p_end_date IS NULL OR (COALESCE(s.scan_content_updated_at, s.created_at) <= p_end_date))
    ),
    -- Since scan_pages can match multiple pages for a single scan, we need to aggregate/distinct to avoid duplicate scans in results.
    -- We take the highest relevance score and the first snippet for a scan.
    deduped_scans AS (
        SELECT 
            m.id, m.scan_name, m.folder_id, m.no_of_pages, m.page_names_in_order, 
            m.created_at, m.updated_at, m.password, m.pdf_quality_level, m.scan_gd_backup_id, 
            m.thumbnail_gd_backup_id, m.last_backed_up_at, m.scan_content_updated_at, 
            m.pdf_page_size, m.last_ocr_at,
            (array_agg(m.relevance_score ORDER BY m.relevance_score DESC))[1] as max_score,
            (array_agg(m.snippet ORDER BY m.relevance_score DESC))[1] as max_snippet,
            (array_agg(m.page_number ORDER BY m.relevance_score DESC))[1] as max_page_number
        FROM 
            matched_scans m
        GROUP BY 
            m.id, m.scan_name, m.folder_id, m.no_of_pages, m.page_names_in_order, 
            m.created_at, m.updated_at, m.password, m.pdf_quality_level, m.scan_gd_backup_id, 
            m.thumbnail_gd_backup_id, m.last_backed_up_at, m.scan_content_updated_at, 
            m.pdf_page_size, m.last_ocr_at
    )
    SELECT 
        d.id, d.scan_name, d.folder_id, d.no_of_pages, d.page_names_in_order, 
        d.created_at, d.updated_at, d.password, d.pdf_quality_level, d.scan_gd_backup_id, 
        d.thumbnail_gd_backup_id, d.last_backed_up_at, d.scan_content_updated_at, 
        d.pdf_page_size, d.last_ocr_at,
        d.max_snippet as match_snippet,
        d.max_page_number as match_page_number
    FROM 
        deduped_scans d
    ORDER BY 
        d.max_score DESC, 
        COALESCE(d.scan_content_updated_at, d.created_at) DESC
    LIMIT p_limit;
END;
$$ LANGUAGE plpgsql;
