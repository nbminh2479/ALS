import { NextRequest, NextResponse } from "next/server";
import { createAdminClient } from "@/lib/supabase/admin";

export async function GET(request: NextRequest) {
  try {
    const adminClient = createAdminClient();
    const { data, error } = await adminClient.rpc("process_due_auto_replies");

    if (error) {
      console.error("[Process Pending AutoReplies RPC Error]:", error);
      return NextResponse.json({ error: error.message }, { status: 500 });
    }

    return NextResponse.json({ success: true, processedCount: data || 0 });
  } catch (err: any) {
    console.error("[Process Pending AutoReplies Exception]:", err);
    return NextResponse.json({ error: err.message || "Lỗi máy chủ" }, { status: 500 });
  }
}
