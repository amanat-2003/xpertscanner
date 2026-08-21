# Free LLM Server - API Documentation

The Free LLM Server acts as a proxy that provides a unified, standard OpenAI-compatible API interface. It abstracts away multiple LLM providers (Groq, Gemini, Mistral, Cohere, etc.) behind a single endpoint and automatically load-balances requests to maximize free-tier limits.

This document provides frontend and backend engineers with the necessary details to integrate and call the API correctly.

---

## 🔗 Base URL

The API is currently live and deployed at:
```text
https://free-llm-server.onrender.com
```
*(If running locally, the base URL is `http://localhost:4000`)*

---

## 🔒 Authentication

All API requests must include an `Authorization` header with a Bearer token. 

```http
Authorization: Bearer <YOUR_API_KEY>
```
*Note: In the default configuration, use your `LITELLM_MASTER_KEY`.*

---

## 🧠 Available Models

Instead of calling specific provider models (e.g., `gemini-1.5-flash`), you must use the pre-configured routing alias:

* **`free-models`**: This is the unified model alias. When you request `free-models`, the server automatically routes the request to the healthiest and least-used provider in the pool (e.g., Groq, Gemini, Mistral, Cohere, or OpenRouter).

---

## 📍 Endpoints

### 1. Chat Completions
Generates a response for the given chat conversation. This is the primary endpoint for interacting with the LLMs.

**Endpoint:** `POST /v1/chat/completions`

**Headers:**
* `Content-Type: application/json`
* `Authorization: Bearer <YOUR_API_KEY>`

**Request Body (JSON):**
| Field | Type | Required | Description |
| :--- | :--- | :--- | :--- |
| `model` | string | **Yes** | Must be set to `"free-models"`. |
| `messages` | array | **Yes** | A list of message objects comprising the conversation. |
| `stream` | boolean | No | If `true`, partial message deltas will be sent via Server-Sent Events (SSE). |
| `temperature` | float | No | Sampling temperature (0.0 to 2.0). Default varies by provider. |
| `max_tokens` | integer | No | The maximum number of tokens to generate. |

**Message Object Structure:**
| Field | Type | Description |
| :--- | :--- | :--- |
| `role` | string | The role of the messages author (`system`, `user`, or `assistant`). |
| `content` | string | The contents of the message. |

---

## 💻 Code Examples

Because the proxy is strictly OpenAI-compatible, you can use standard HTTP clients or the official OpenAI SDKs to interact with it.

### Option 1: Using the Official OpenAI SDK (Recommended)

Since the proxy mimics OpenAI, you can simply change the `baseURL` and `apiKey` in standard OpenAI client libraries.

#### **Python / Backend**
```python
from openai import OpenAI

client = OpenAI(
    base_url="https://free-llm-server.onrender.com/v1",
    api_key="<YOUR_API_KEY>"
)

response = client.chat.completions.create(
    model="free-models",
    messages=[
        {"role": "system", "content": "You are a helpful assistant."},
        {"role": "user", "content": "Explain load balancing in one sentence."}
    ]
)

print(response.choices[0].message.content)
```

#### **JavaScript / Node.js**
```javascript
import OpenAI from 'openai';

const openai = new OpenAI({
  baseURL: 'https://free-llm-server.onrender.com/v1',
  apiKey: '<YOUR_API_KEY>', 
});

async function main() {
  const completion = await openai.chat.completions.create({
    model: 'free-models',
    messages: [
      { role: 'system', content: 'You are a helpful assistant.' },
      { role: 'user', content: 'Explain load balancing in one sentence.' }
    ],
  });
  console.log(completion.choices[0].message.content);
}

main();
```

---

### Option 2: Using Raw HTTP (Fetch / cURL)

If you are calling the API directly from a frontend or environments without the OpenAI SDK.

#### **JavaScript (Fetch - Non-Streaming)**
```javascript
async function fetchChatCompletion() {
  const response = await fetch('https://free-llm-server.onrender.com/v1/chat/completions', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer <YOUR_API_KEY>'
    },
    body: JSON.stringify({
      model: 'free-models',
      messages: [
        { role: 'user', content: 'Write a haiku about APIs.' }
      ]
    })
  });

  const data = await response.json();
  console.log(data.choices[0].message.content);
}
```

#### **JavaScript (Fetch - Streaming SSE)**
For real-time ChatGPT-like typing effects:
```javascript
async function streamChatCompletion() {
  const response = await fetch('https://free-llm-server.onrender.com/v1/chat/completions', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer <YOUR_API_KEY>'
    },
    body: JSON.stringify({
      model: 'free-models',
      messages: [{ role: 'user', content: 'Count from 1 to 5.' }],
      stream: true // Enable streaming
    })
  });

  const reader = response.body.getReader();
  const decoder = new TextDecoder("utf-8");

  while (true) {
    const { done, value } = await reader.read();
    if (done) break;
    
    // Decode the stream chunk
    const chunk = decoder.decode(value, { stream: true });
    
    // Parse SSE lines. Standard OpenAI streams start with "data: "
    const lines = chunk.split('\n').filter(line => line.trim() !== '');
    for (const line of lines) {
      if (line === 'data: [DONE]') return;
      if (line.startsWith('data: ')) {
        const data = JSON.parse(line.slice(6));
        const delta = data.choices[0].delta.content;
        if (delta) {
          process.stdout.write(delta); // Or append to UI element
        }
      }
    }
  }
}
```

---

## ⚠️ Best Practices & Security

1. **Do not hardcode API Keys in Frontend Apps**: If you are building a mobile or web app, do not embed the `LITELLM_MASTER_KEY` directly in your client code. Instead, route requests through your own secure backend, or configure LiteLLM to generate and validate JWT tokens for your users.
2. **Handle Fallbacks Gracefully**: While the server automatically falls back across different LLM providers internally, it is still possible for all providers to fail simultaneously. Ensure your application handles standard HTTP 5xx errors smoothly.
