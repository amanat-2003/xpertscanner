# AI Assistant Setup Guide

This guide covers the manual steps required to deploy the AI Assistant Edge Function and manage API keys securely in Supabase.

## 1. Setting up the Gemini API Key

You must **never** store the Gemini API key in the Flutter app source code. It should be securely stored in Supabase.

1. Go to your [Supabase Dashboard](https://supabase.com/dashboard).
2. Select your project.
3. Go to **Settings** (gear icon) -> **Edge Functions**.
4. Under **Secrets**, click **Add new secret**.
5. Name the secret: `GEMINI_API_KEY`.
6. Paste your Gemini API key as the value and save.

*Alternatively, using the Supabase CLI:*
```bash
supabase secrets set GEMINI_API_KEY=your_actual_api_key_here
```

## 2. Creating the Edge Function

The Edge Function handles requests from the app, securely injects the API key, and streams responses back.

1. Initialize Supabase locally if you haven't already:
```bash
supabase init
```

2. Create a new Edge Function:
```bash
supabase functions new ai-assistant
```

3. Open `supabase/functions/ai-assistant/index.ts` and paste the following code (This is a simplified version, the actual implementation will handle streaming chunks):

```typescript
import { serve } from "https://deno.land/std@0.168.0/http/server.ts"

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  try {
    const { mode, context, history, prompt } = await req.json()
    const apiKey = Deno.env.get('GEMINI_API_KEY')

    if (!apiKey) {
      throw new Error('Missing Gemini API Key')
    }

    // Logic for interacting with Gemini API goes here
    // If mode === 'suggest', return JSON array of questions
    // If mode === 'chat', use fetch to hit Gemini's stream endpoint and pipe the response

    return new Response(JSON.stringify({ status: "success" }), {
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      status: 200,
    })

  } catch (error) {
    return new Response(JSON.stringify({ error: error.message }), {
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      status: 400,
    })
  }
})
```

4. Deploy the function:
```bash
supabase functions deploy ai-assistant
```
