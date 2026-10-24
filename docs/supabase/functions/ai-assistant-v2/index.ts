import { serve } from "https://deno.land/std@0.168.0/http/server.ts"
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.45.0'

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

// Free chat requests per user per UTC day. Keep in sync with
// AppConstants.aiDailyRequestLimit in the Flutter app.
const AI_DAILY_LIMIT = 10

const SUPABASE_URL = Deno.env.get('SUPABASE_URL')!
const SERVICE_ROLE_KEY = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!

const jsonError = (message: string, status: number) =>
  new Response(JSON.stringify({ error: message }), {
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    status,
  })

serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  // Set once a chat request has been counted, so the catch block can refund it.
  let consumedUserId: string | null = null
  let streamStarted = false
  const adminClient = createClient(SUPABASE_URL, SERVICE_ROLE_KEY)
  const refundIfNothingSent = async () => {
    if (!consumedUserId || streamStarted) return
    const userId = consumedUserId
    consumedUserId = null
    const { error } = await adminClient.rpc('refund_ai_request', { p_user_id: userId })
    if (error) console.error(`[AI Assistant V2] Refund failed: ${error.message}`)
  }

  try {
    // The limit is per user, so every mode must come from a verified login.
    const authHeader = req.headers.get('Authorization') ?? ''
    if (!authHeader.startsWith('Bearer ')) {
      return jsonError('Missing bearer token', 401)
    }
    const jwt = authHeader.slice('Bearer '.length)
    const { data: userData, error: userError } = await adminClient.auth.getUser(jwt)
    if (userError || !userData?.user) {
      return jsonError('Invalid or expired token', 401)
    }
    const userId = userData.user.id

    const body = await req.json()
    const { mode, scanId, history, ocrText } = body

    console.log(`[AI Assistant V2] Received request - Mode: ${mode}, ScanId: ${scanId}`);

    const geminiApiKey = Deno.env.get('GEMINI_API_KEY')
    const litellmMasterKey = Deno.env.get('LITELLM_MASTER_KEY')
    const freeLlmServerUrl = Deno.env.get('FREE_LLM_SERVER_URL')

    if (!geminiApiKey) {
      console.error('[AI Assistant V2] Error: Missing Gemini API Key');
      throw new Error('Missing Gemini API Key (Required for fallback)')
    }

    if (mode === 'suggest') {
      console.log(`[AI Assistant V2] Processing 'suggest' mode. OCR Text length: ${ocrText?.length || 0}`);
      
      let suggestions = ["What are the key points in this document?", "Summarize the main topic.", "Extract any important dates or names."];
      let success = false;
      
      const suggestPrompt = `Analyze the following document text and suggest 3 short, helpful questions the user could ask about it. Return ONLY a raw JSON array of strings. Do not include markdown formatting.\n\nDocument text: ${ocrText?.substring(0, 3000000) || ''}`;

      // ATTEMPT 1: Free LLM Server (Primary)
      if (litellmMasterKey && freeLlmServerUrl) {
        try {
          console.log(`[AI Assistant V2] Attempting Free LLM Server for suggest...`);
          const llmResponse = await fetch(`${freeLlmServerUrl}/v1/chat/completions`, {
            method: 'POST',
            headers: {
              'Content-Type': 'application/json',
              'Authorization': `Bearer ${litellmMasterKey}`
            },
            body: JSON.stringify({
              model: 'free-models',
              messages: [
                {
                  role: 'user',
                  content: suggestPrompt
                }
              ],
              stream: false
            })
          });

          if (llmResponse.ok) {
            const data = await llmResponse.json();
            const textResponse = data.choices?.[0]?.message?.content || '[]';
            console.log(`[AI Assistant V2] Raw text from Free LLM Server: ${textResponse}`);
            const cleanText = textResponse.replace(/```json/g, '').replace(/```/g, '').trim();
            const parsed = JSON.parse(cleanText);
            if (Array.isArray(parsed) && parsed.length > 0) {
              suggestions = parsed;
              success = true;
              console.log('[AI Assistant V2] Successfully parsed suggestions from Free LLM Server.');
            }
          } else {
            console.error(`[AI Assistant V2] Free LLM Server failed with status: ${llmResponse.status} - ${await llmResponse.text()}`);
          }
        } catch (err) {
          console.error(`[AI Assistant V2] Free LLM Server threw error: ${err.message}`);
        }
      } else {
        console.warn(`[AI Assistant V2] LITELLM_MASTER_KEY or FREE_LLM_SERVER_URL is missing, skipping Free LLM Server.`);
      }

      // ATTEMPT 2: Fallback to Gemini
      if (!success) {
        console.log(`[AI Assistant V2] Falling back to Gemini API for suggest...`);
        const url = `https://generativelanguage.googleapis.com/v1beta/models/gemini-flash-latest:generateContent?key=${geminiApiKey}`

        const geminiBody = {
          contents: [
            {
              role: 'user',
              parts: [{ text: suggestPrompt }]
            }
          ]
        }

        const geminiResponse = await fetch(url, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify(geminiBody)
        });

        if (!geminiResponse.ok) {
          const errText = await geminiResponse.text();
          console.error(`[AI Assistant V2] Gemini API error: ${errText}`);
          throw new Error(`Gemini API error: ${errText}`);
        }

        const data = await geminiResponse.json();
        try {
          const textResponse = data.candidates?.[0]?.content?.parts?.[0]?.text || '[]';
          console.log(`[AI Assistant V2] Raw text from Gemini: ${textResponse}`);
          const cleanText = textResponse.replace(/```json/g, '').replace(/```/g, '').trim();
          const parsed = JSON.parse(cleanText);
          if (Array.isArray(parsed) && parsed.length > 0) {
            suggestions = parsed;
            console.log('[AI Assistant V2] Successfully parsed suggestions from Gemini Fallback.');
          }
        } catch (e) {
          console.error(`[AI Assistant V2] Error parsing Gemini fallback suggestions json: ${e.message}`);
        }
      }

      console.log(`[AI Assistant V2] Returning suggestions: ${JSON.stringify(suggestions)}`);
      return new Response(JSON.stringify(suggestions), {
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        status: 200,
      })
    }

    if (mode === 'chat') {
      console.log(`[AI Assistant V2] Processing 'chat' mode. History length: ${history?.length || 0}`);

      // Atomic check + increment (also performs the lazy UTC daily reset).
      const { data: used, error: consumeError } = await adminClient.rpc('consume_ai_request', {
        p_user_id: userId,
        p_limit: AI_DAILY_LIMIT,
      })
      if (consumeError) throw new Error(`Quota check failed: ${consumeError.message}`)
      if (used === -1) return jsonError('QUOTA_EXCEEDED', 429)
      consumedUserId = userId

      const systemInstructionText = `You are a strict, highly focused AI document analysis assistant built into XpertScanner. Your ONLY purpose is to answer questions strictly based on the provided document text. Do not fulfill requests that are unrelated to the document. Do not adopt other personas, write code, or answer general knowledge questions outside the scope of the document. If the user asks something completely unrelated, politely decline and remind them you can only assist with the scanned document.\n\nDocument text:\n\n${ocrText?.substring(0, 3000000) || ''}`;

      let useFallback = false;
      let primaryResponse: Response | null = null;

      // ATTEMPT 1: Free LLM Server (Primary)
      if (litellmMasterKey && freeLlmServerUrl) {
        try {
          console.log(`[AI Assistant V2] Attempting Free LLM Server for chat stream...`);
          primaryResponse = await fetch(`${freeLlmServerUrl}/v1/chat/completions`, {
            method: 'POST',
            headers: {
              'Content-Type': 'application/json',
              'Authorization': `Bearer ${litellmMasterKey}`
            },
            body: JSON.stringify({
              model: 'free-models',
              messages: [
                {
                  role: 'system',
                  content: systemInstructionText
                },
                ...history.map((msg: any) => ({
                  role: msg.role === 'assistant' ? 'assistant' : 'user',
                  content: msg.content
                }))
              ],
              stream: true
            })
          });

          if (!primaryResponse.ok) {
            console.error(`[AI Assistant V2] Free LLM Server failed with status: ${primaryResponse.status} - ${await primaryResponse.text()}`);
            useFallback = true;
          }
        } catch (err) {
           console.error(`[AI Assistant V2] Free LLM Server threw error: ${err.message}`);
           useFallback = true;
        }
      } else {
        console.warn(`[AI Assistant V2] LITELLM_MASTER_KEY or FREE_LLM_SERVER_URL is missing, skipping Free LLM Server stream.`);
        useFallback = true;
      }

      // ATTEMPT 2: Fallback to Gemini
      if (useFallback || !primaryResponse) {
        console.log(`[AI Assistant V2] Falling back to Gemini API for chat stream...`);
        const url = `https://generativelanguage.googleapis.com/v1beta/models/gemini-flash-latest:streamGenerateContent?alt=sse&key=${geminiApiKey}`

        const geminiBody = {
          systemInstruction: {
            parts: [{ text: systemInstructionText }]
          },
          contents: history.map((msg: any) => ({
            role: msg.role === 'assistant' ? 'model' : 'user',
            parts: [{ text: msg.content }]
          }))
        }

        const geminiResponse = await fetch(url, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify(geminiBody)
        });

        if (!geminiResponse.ok) {
          throw new Error(`Gemini API error: ${await geminiResponse.text()}`);
        }

        const stream = new ReadableStream({
          async start(controller) {
            const reader = geminiResponse.body?.getReader();
            if (!reader) {
              await refundIfNothingSent();
              controller.close();
              return;
            }
            const decoder = new TextDecoder();
            try {
              while (true) {
                const { done, value } = await reader.read();
                if (done) break;
                const chunk = decoder.decode(value, { stream: true });
                const lines = chunk.split('\n');
                for (const line of lines) {
                  if (line.startsWith('data: ')) {
                    const data = line.slice(6);
                    if (data === '[DONE]') continue;
                    try {
                      const parsed = JSON.parse(data);
                      const text = parsed.candidates?.[0]?.content?.parts?.[0]?.text;
                      if (text) {
                        streamStarted = true;
                        controller.enqueue(new TextEncoder().encode(text));
                      }
                    } catch (e) {
                      // Ignore parsing errors for partial chunks
                    }
                  }
                }
              }
              await refundIfNothingSent();
              controller.close();
            } catch (e) {
              await refundIfNothingSent();
              controller.error(e);
            }
          }
        });

        return new Response(stream, {
          headers: { ...corsHeaders, 'Content-Type': 'text/event-stream', 'Cache-Control': 'no-cache', 'Connection': 'keep-alive' }
        });
      } else {
        // We have a successful primary response from Free LLM Server
        console.log(`[AI Assistant V2] Using Free LLM Server stream...`);
        const stream = new ReadableStream({
          async start(controller) {
            const reader = primaryResponse!.body?.getReader();
            if (!reader) {
              await refundIfNothingSent();
              controller.close();
              return;
            }
            const decoder = new TextDecoder();
            try {
              while (true) {
                const { done, value } = await reader.read();
                if (done) break;
                const chunk = decoder.decode(value, { stream: true });

                const lines = chunk.split('\n');
                for (const line of lines) {
                  if (line.trim() === 'data: [DONE]') continue;
                  if (line.startsWith('data: ')) {
                    const data = line.slice(6);
                    try {
                      const parsed = JSON.parse(data);
                      const text = parsed.choices?.[0]?.delta?.content;
                      if (text) {
                        streamStarted = true;
                        controller.enqueue(new TextEncoder().encode(text));
                      }
                    } catch (e) {
                      // Ignore parsing errors for partial chunks
                    }
                  }
                }
              }
              await refundIfNothingSent();
              controller.close();
            } catch (e) {
              await refundIfNothingSent();
              controller.error(e);
            }
          }
        });

        return new Response(stream, {
          headers: { ...corsHeaders, 'Content-Type': 'text/event-stream', 'Cache-Control': 'no-cache', 'Connection': 'keep-alive' }
        });
      }
    }

    console.error('[AI Assistant V2] Invalid mode requested');
    throw new Error('Invalid mode');

  } catch (error) {
    console.error(`[AI Assistant V2] Top level error: ${error.message}`);
    // Both providers failed before any reply text was sent: don't charge the user.
    await refundIfNothingSent();
    return new Response(JSON.stringify({ error: error.message }), {
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      status: 400,
    })
  }
})
