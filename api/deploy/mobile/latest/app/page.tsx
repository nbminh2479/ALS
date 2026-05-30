"use client";
import { useState, useRef } from "react";

export default function VoiceTestPage() {
  const [status, setStatus] = useState<string>("Ready");
  const [result, setResult] = useState<any>(null);
  const mediaRecorderRef = useRef<MediaRecorder | null>(null);
  const audioChunksRef = useRef<Blob[]>([]);

  const startRecording = async () => {
    try {
      const stream = await navigator.mediaDevices.getUserMedia({ audio: true });
      const mediaRecorder = new MediaRecorder(stream, { mimeType: 'audio/webm' });
      mediaRecorderRef.current = mediaRecorder;
      audioChunksRef.current = [];

      mediaRecorder.ondataavailable = (event) => {
        if (event.data.size > 0) {
          audioChunksRef.current.push(event.data);
        }
      };

      mediaRecorder.onstop = async () => {
        setStatus("Processing audio...");
        const audioBlob = new Blob(audioChunksRef.current, { type: 'audio/webm' });
        
        // Convert to base64
        const reader = new FileReader();
        reader.readAsDataURL(audioBlob);
        reader.onloadend = async () => {
          const base64Data = (reader.result as string).split(',')[1];
          await sendToApi(base64Data);
        };
      };

      mediaRecorder.start();
      setStatus("Recording...");
    } catch (err) {
      console.error(err);
      setStatus("Error accessing microphone");
    }
  };

  const stopRecording = () => {
    if (mediaRecorderRef.current && mediaRecorderRef.current.state === "recording") {
      mediaRecorderRef.current.stop();
      setStatus("Stopped recording.");
      // Stop all tracks to release mic
      mediaRecorderRef.current.stream.getTracks().forEach(track => track.stop());
    }
  };

  const sendToApi = async (base64Audio: string) => {
    setStatus("Sending to API...");
    try {
      const response = await fetch("/api/voice/navigate", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ audio: base64Audio }),
      });
      const data = await response.json();
      setResult(data);
      setStatus("Success!");
    } catch (err) {
      console.error(err);
      setStatus("API Error");
    }
  };

  return (
    <div style={{ padding: 40, fontFamily: 'sans-serif' }}>
      <h1>Test Voice Command API</h1>
      <p>Status: <strong>{status}</strong></p>
      
      <div style={{ display: 'flex', gap: 10, marginBottom: 20 }}>
        <button 
          onClick={startRecording} 
          style={{ padding: '10px 20px', background: 'red', color: 'white', border: 'none', borderRadius: 5, cursor: 'pointer' }}
          disabled={status === "Recording..."}
        >
          Start Recording
        </button>
        <button 
          onClick={stopRecording}
          style={{ padding: '10px 20px', background: 'black', color: 'white', border: 'none', borderRadius: 5, cursor: 'pointer' }}
          disabled={status !== "Recording..."}
        >
          Stop & Send
        </button>
      </div>

      <div>
        <h3>JSON Response:</h3>
        <pre style={{ background: '#f4f4f4', padding: 15, borderRadius: 5, minHeight: 100 }}>
          {result ? JSON.stringify(result, null, 2) : "Waiting for response..."}
        </pre>
      </div>
    </div>
  );
}
