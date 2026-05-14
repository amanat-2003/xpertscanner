// Supabase Edge Function: delete-user
//
// Deletes the calling user's account and all related rows. Must be deployed
// with the service-role key available in env (auto-injected by Supabase).
//
// Deploy:
//   supabase functions deploy delete-user
//
// Invoke from client (Dart):
//   await supabase.functions.invoke('delete-user');

// deno-lint-ignore-file no-explicit-any
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.45.0';

const SUPABASE_URL = Deno.env.get('SUPABASE_URL')!;
const SERVICE_ROLE_KEY = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    // Verify the caller's JWT and resolve their user_id.
    const authHeader = req.headers.get('Authorization') ?? '';
    if (!authHeader.startsWith('Bearer ')) {
      return json({ error: 'Missing bearer token' }, 401);
    }
    const jwt = authHeader.slice('Bearer '.length);

    const userClient = createClient(SUPABASE_URL, SERVICE_ROLE_KEY, {
      global: { headers: { Authorization: `Bearer ${jwt}` } },
    });

    const { data: userData, error: userError } = await userClient.auth.getUser(jwt);
    if (userError || !userData?.user) {
      return json({ error: 'Invalid or expired token' }, 401);
    }
    const userId = userData.user.id;

    // Use the service-role client for cascade-delete + auth.admin removal.
    const adminClient = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);

    // Delete app data first (RLS would block this for the user themselves
    // in some setups; service role bypasses it).
    await adminClient.from('scans').delete().eq('user_id', userId);
    await adminClient.from('folders').delete().eq('user_id', userId);
    await adminClient.from('users').delete().eq('user_id', userId);

    // Finally delete the auth user. This invalidates all sessions.
    const { error: deleteError } = await adminClient.auth.admin.deleteUser(userId);
    if (deleteError) {
      return json({ error: deleteError.message }, 500);
    }

    return json({ ok: true });
  } catch (e: any) {
    return json({ error: e?.message ?? 'Unknown error' }, 500);
  }
});

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });
}
