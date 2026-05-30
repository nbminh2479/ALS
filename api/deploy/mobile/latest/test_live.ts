import { GoogleGenAI, Modality } from "@google/genai";
import * as dotenv from "dotenv";

dotenv.config({ path: ".env.local" });

async function main() {
  const genai = new GoogleGenAI({ 
    apiKey: process.env.GEMINI_API_KEY,
    httpOptions: { apiVersion: 'v1alpha' }
  });
  const session = await genai.live.connect({
    model: "gemini-3.1-flash-live-preview",
    config: {
      responseModalities: [Modality.TEXT, Modality.AUDIO],
    },
    callbacks: {
      onopen: () => {
        console.log("Connected");
      },
      onmessage: (msg) => {
        console.log("Message:", JSON.stringify(msg, null, 2));
      },
      onclose: (event) => {
        console.log("Closed:", event);
      },
      onerror: (err) => {
        console.error("Error:", err);
      },
    },
  });

  console.log("Session connected, sending message...");
  (session as any).sendClientContent({
    turns: [
      {
        role: "user",
        parts: [{ text: "Hello, reply with JSON: { \"response\": \"hi\" }" }],
      },
    ],
    turnComplete: true,
  });
}

main().catch(console.error);
