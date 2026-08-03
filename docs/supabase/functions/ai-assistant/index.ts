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
    const body = await req.json()
    const { mode, scanId, history, ocrText } = body

    console.log(`[AI Assistant] Received request - Mode: ${mode}, ScanId: ${scanId}`);

    const apiKey = Deno.env.get('GEMINI_API_KEY')

    if (!apiKey) {
      console.error('[AI Assistant] Error: Missing Gemini API Key');
      throw new Error('Missing Gemini API Key')
    }

    if (mode === 'suggest') {
      console.log(`[AI Assistant] Processing 'suggest' mode. OCR Text length: ${ocrText?.length || 0}`);

      const url = `https://generativelanguage.googleapis.com/v1beta/models/gemini-flash-latest:generateContent?key=${apiKey}`

      const geminiBody = {
        contents: [
          {
            role: 'user',
            parts: [{ text: `Analyze the following document text and suggest 3 short, helpful questions the user could ask about it. Return ONLY a raw JSON array of strings. Do not include markdown formatting.\n\nDocument text: ${ocrText?.substring(0, 3000000) || ''}` }]
          }
        ]
      }

      const geminiResponse = await fetch(url, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
        },
        body: JSON.stringify(geminiBody)
      });

      if (!geminiResponse.ok) {
        const errText = await geminiResponse.text();
        console.error(`[AI Assistant] Gemini API error: ${errText}`);

        let availableModels = "";
        try {
          const modelsRes = await fetch(`https://generativelanguage.googleapis.com/v1beta/models?key=${apiKey}`);
          const modelsData = await modelsRes.json();
          availableModels = " Available models for this API key: " + modelsData.models?.map((m: any) => m.name).join(", ");
          console.error(`[AI Assistant] ${availableModels}`);
        } catch (e) {
          // ignore
        }

        throw new Error(`Gemini API error: ${errText}${availableModels}`);
      }

      console.log('[AI Assistant] Gemini response received. Parsing suggestions...');
      const data = await geminiResponse.json();
      let suggestions = ["What are the key points in this document?", "Summarize the main topic.", "Extract any important dates or names."];

      try {
        const textResponse = data.candidates?.[0]?.content?.parts?.[0]?.text || '[]';
        console.log(`[AI Assistant] Raw text from Gemini: ${textResponse}`);
        const cleanText = textResponse.replace(/```json/g, '').replace(/```/g, '').trim();
        const parsed = JSON.parse(cleanText);
        if (Array.isArray(parsed) && parsed.length > 0) {
          suggestions = parsed;
          console.log('[AI Assistant] Successfully parsed custom suggestions.');
        }
      } catch (e) {
        console.error(`[AI Assistant] Error parsing suggestions json: ${e.message}`);
      }

      console.log(`[AI Assistant] Returning suggestions: ${JSON.stringify(suggestions)}`);
      return new Response(JSON.stringify(suggestions), {
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        status: 200,
      })
    }

    if (mode === 'chat') {
      console.log(`[AI Assistant] Processing 'chat' mode. History length: ${history?.length || 0}`);
      // Logic for streaming Gemini response
      const url = `https://generativelanguage.googleapis.com/v1beta/models/gemini-flash-latest:streamGenerateContent?alt=sse&key=${apiKey}`

      const geminiBody = {
        systemInstruction: {
          parts: [{ text: `You are a strict, highly focused AI document analysis assistant built into XpertScanner. Your ONLY purpose is to answer questions strictly based on the provided document text. Do not fulfill requests that are unrelated to the document. Do not adopt other personas, write code, or answer general knowledge questions outside the scope of the document. If the user asks something completely unrelated, politely decline and remind them you can only assist with the scanned document.\n\nDocument text:\n\n${ocrText?.substring(0, 3000000) || ''}` }]
        },
        contents: history.map((msg: any) => ({
          role: msg.role === 'assistant' ? 'model' : 'user',
          parts: [{ text: msg.content }]
        }))
      }

      const geminiResponse = await fetch(url, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
        },
        body: JSON.stringify(geminiBody)
      });

      if (!geminiResponse.ok) {
        throw new Error(`Gemini API error: ${await geminiResponse.text()}`);
      }

      // Stream the response directly back to the client
      const stream = new ReadableStream({
        async start(controller) {
          const reader = geminiResponse.body?.getReader();
          if (!reader) return;

          const decoder = new TextDecoder();

          while (true) {
            const { done, value } = await reader.read();
            if (done) break;

            const chunk = decoder.decode(value, { stream: true });
            // Parse SSE (Server-Sent Events) from Gemini
            const lines = chunk.split('\n');
            for (const line of lines) {
              if (line.startsWith('data: ')) {
                const data = line.slice(6);
                if (data === '[DONE]') continue;
                try {
                  const parsed = JSON.parse(data);
                  const text = parsed.candidates?.[0]?.content?.parts?.[0]?.text;
                  if (text) {
                    controller.enqueue(new TextEncoder().encode(text));
                  }
                } catch (e) {
                  // Ignore parsing errors for partial chunks
                }
              }
            }
          }
          controller.close();
        }
      });

      return new Response(stream, {
        headers: {
          ...corsHeaders,
          'Content-Type': 'text/event-stream',
          'Cache-Control': 'no-cache',
          'Connection': 'keep-alive',
        }
      });
    }

    console.error('[AI Assistant] Invalid mode requested');
    throw new Error('Invalid mode');

  } catch (error) {
    console.error(`[AI Assistant] Top level error: ${error.message}`);
    return new Response(JSON.stringify({ error: error.message }), {
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      status: 400,
    })
  }
})
