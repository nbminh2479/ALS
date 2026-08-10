import { NextResponse } from "next/server";
import { createClient } from "@/lib/supabase/server";

export async function GET() {
  try {
    const supabase = await createClient();
    
    // Lấy danh sách Topic từ CSDL
    const { data: topics, error } = await supabase
      .from("topics")
      .select("id, name, parent_topic_id")
      .order("name");

    if (error) {
      console.error("[GET /api/topics/list] DB Error:", error);
      return NextResponse.json({ topics: [] }, { status: 500 });
    }

    const filteredTopics = (topics || []).filter((t: any) => t.name && t.name.trim().toLowerCase() !== "notopic");

    return NextResponse.json({ topics: filteredTopics });
  } catch (err: any) {
    console.error("[GET /api/topics/list] Exception:", err);
    return NextResponse.json({ topics: [] }, { status: 500 });
  }
}
