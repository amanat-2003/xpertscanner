-- Migration for AI Assistant Features

-- 1. Modify existing `scans` table to support suggested questions
ALTER TABLE public.scans
ADD COLUMN IF NOT EXISTS suggested_questions text[] DEFAULT '{}'::text[];

-- 2. Create `scan_chats` table
CREATE TABLE IF NOT EXISTS public.scan_chats (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  scan_id uuid NOT NULL,
  user_id uuid NOT NULL,
  created_at timestamp with time zone DEFAULT now(),
  CONSTRAINT scan_chats_pkey PRIMARY KEY (id),
  CONSTRAINT scan_chats_scan_id_fkey FOREIGN KEY (scan_id) REFERENCES scans (id) ON DELETE CASCADE,
  CONSTRAINT scan_chats_user_id_fkey FOREIGN KEY (user_id) REFERENCES users (user_id) ON DELETE CASCADE
) TABLESPACE pg_default;

-- Create index for faster querying by scan
CREATE INDEX IF NOT EXISTS scan_chats_scan_id_idx ON public.scan_chats USING btree (scan_id) TABLESPACE pg_default;

-- 3. Create `scan_messages` table
CREATE TABLE IF NOT EXISTS public.scan_messages (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  chat_id uuid NOT NULL,
  role text NOT NULL, -- 'user' or 'assistant'
  content text NOT NULL,
  created_at timestamp with time zone DEFAULT now(),
  CONSTRAINT scan_messages_pkey PRIMARY KEY (id),
  CONSTRAINT scan_messages_chat_id_fkey FOREIGN KEY (chat_id) REFERENCES scan_chats (id) ON DELETE CASCADE,
  CONSTRAINT scan_messages_role_check CHECK (role = ANY (ARRAY['user'::text, 'assistant'::text]))
) TABLESPACE pg_default;

-- Create index for faster querying by chat
CREATE INDEX IF NOT EXISTS scan_messages_chat_id_idx ON public.scan_messages USING btree (chat_id) TABLESPACE pg_default;

-- 4. Enable Row Level Security (RLS)
ALTER TABLE public.scan_chats ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.scan_messages ENABLE ROW LEVEL SECURITY;

-- 5. RLS Policies
-- Users can only see and manage their own chats
CREATE POLICY "Users can manage their own scan chats" ON public.scan_chats
  FOR ALL USING (auth.uid() = user_id);

-- Users can only see and manage messages for their own chats
-- (Requires a join with scan_chats for security, though for simpler RLS we often just rely on app logic if safe)
CREATE POLICY "Users can manage messages in their chats" ON public.scan_messages
  FOR ALL USING (
    chat_id IN (
      SELECT id FROM public.scan_chats WHERE user_id = auth.uid()
    )
  );
