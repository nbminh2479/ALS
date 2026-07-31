import { NextRequest, NextResponse } from "next/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { createClient } from "@/lib/supabase/server";

export async function POST(request: NextRequest) {
  try {
    const body = await request.json();
    const { mission_id } = body;

    const supabaseServer = await createClient();
    const { data: { user } } = await supabaseServer.auth.getUser();

    if (!user) {
      return NextResponse.json({ error: "Bạn chưa đăng nhập" }, { status: 401 });
    }

    if (!mission_id) {
      return NextResponse.json({ error: "Thiếu mission_id" }, { status: 400 });
    }

    const adminClient = createAdminClient();

    // Gọi hàm RPC PostgreSQL hoàn thành nhiệm vụ và cộng điểm thi đua
    const { data: rpcRes, error: rpcErr } = await adminClient.rpc("complete_community_mission", {
      p_mission_id: mission_id,
      p_user_id: user.id,
    });

    if (rpcErr) {
      console.error("[RPC Complete Mission Error]:", rpcErr);
      return NextResponse.json({ error: rpcErr.message }, { status: 500 });
    }

    if (rpcRes && !rpcRes.success) {
      return NextResponse.json({ error: rpcRes.error }, { status: 400 });
    }

    return NextResponse.json({ success: true, result: rpcRes });
  } catch (err: any) {
    console.error("[POST Complete Mission Error]:", err);
    return NextResponse.json({ error: err.message || "Lỗi máy chủ" }, { status: 500 });
  }
}
