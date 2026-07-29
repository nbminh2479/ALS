import { NextRequest, NextResponse } from "next/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { createClient } from "@/lib/supabase/server";

export async function POST(request: NextRequest) {
  try {
    const supabaseServer = await createClient();
    const { data: { user } } = await supabaseServer.auth.getUser();

    if (!user) {
      return NextResponse.json({ error: "Bạn chưa đăng nhập" }, { status: 401 });
    }

    const adminClient = createAdminClient();

    // Gọi hàm RPC PostgreSQL điểm danh
    const { data: rpcRes, error: rpcErr } = await adminClient.rpc("check_in_community_member", {
      p_user_id: user.id,
    });

    if (rpcErr) {
      console.error("[RPC Check-in Error]:", rpcErr);
      return NextResponse.json({ error: rpcErr.message }, { status: 500 });
    }

    if (rpcRes && !rpcRes.success) {
      return NextResponse.json({ error: rpcRes.error }, { status: 400 });
    }

    return NextResponse.json({
      success: true,
      message: `🎉 Điểm danh thành công! +${rpcRes.points} XP (Chuỗi: 🔥 ${rpcRes.streak} ngày)`,
      result: rpcRes,
    });
  } catch (err: any) {
    console.error("[POST Check-in Error]:", err);
    return NextResponse.json({ error: err.message || "Lỗi máy chủ" }, { status: 500 });
  }
}
