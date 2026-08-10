"use client";

import { useEffect, useState } from "react";
import { createClient } from "@/lib/supabase/client";

interface Topic {
  id: string;
  name: string;
}

interface TopicSelectorProps {
  value: string;
  onChange: (value: string) => void;
  lessonTitle?: string;
  lessonDescription?: string;
}

export async function resolveTopicIdIfNeeded(topicId: string, _title?: string, _desc?: string): Promise<string> {
  return typeof topicId === "string" ? topicId : String(topicId || "");
}

export default function TopicSelector({ value, onChange }: TopicSelectorProps) {
  const [topics, setTopics] = useState<Topic[]>([]);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    let isMounted = true;
    async function fetchTopics() {
      try {
        const supabase = createClient();
        const { data, error } = await supabase
          .from("topics")
          .select("id, name")
          .order("name", { ascending: true });

        if (isMounted && !error && data) {
          const filtered = (data as Topic[]).filter((t: Topic) => t.name && t.name.trim().toLowerCase() !== "notopic");
          setTopics(filtered);
          if (!value && filtered.length > 0 && typeof onChange === "function") {
            onChange(String(filtered[0].id));
          }
        }
      } catch (e) {
        console.error("Error fetching topics:", e);
      } finally {
        if (isMounted) setLoading(false);
      }
    }

    fetchTopics();
    return () => {
      isMounted = false;
    };
  }, []);

  if (loading) {
    return (
      <div className="w-full px-3.5 py-2.5 text-xs rounded-xl border border-gray-200 bg-gray-50 text-gray-400">
        Đang tải danh sách chủ đề...
      </div>
    );
  }

  return (
    <select
      value={value || ""}
      onChange={(e) => {
        const val = String(e.target.value || "");
        if (typeof onChange === "function") {
          onChange(val);
        }
      }}
      className="w-full px-3.5 py-2.5 text-xs rounded-xl border border-gray-200 bg-white/80 focus:outline-none focus:ring-2 focus:ring-indigo-500 font-medium text-gray-800"
    >
      <option value="" disabled>-- Chọn chủ đề bài học --</option>
      {topics.map((t) => (
        <option key={t.id} value={t.id}>
          {t.name}
        </option>
      ))}
    </select>
  );
}

