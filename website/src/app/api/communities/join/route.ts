import { NextRequest, NextResponse } from "next/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { createClient } from "@/lib/supabase/server";

export async function POST(request: NextRequest) {
  try {
    const body = await request.json();
    const { community_id, action } = body; // action: 'join' | 'leave'

    const supabaseServer = await createClient();
    const { data: { user } } = await supabaseServer.auth.getUser();

    if (!user) {
      return NextResponse.json({ error: "Bạn chưa đăng nhập" }, { status: 401 });
    }

    if (!community_id) {
      return NextResponse.json({ error: "Thiếu community_id" }, { status: 400 });
    }

    const adminClient = createAdminClient();

    if (action === "leave") {
      const { error: leaveErr } = await adminClient
        .from("community_members")
        .delete()
        .eq("community_id", community_id)
        .eq("user_id", user.id);

      if (leaveErr) {
        return NextResponse.json({ error: leaveErr.message }, { status: 500 });
      }

      return NextResponse.json({ success: true, message: "Đã rời khỏi Cộng đồng" });
    }

    if (action === "kick") {
      const { target_user_id } = body;
      if (!target_user_id) {
        return NextResponse.json({ error: "Thiếu target_user_id" }, { status: 400 });
      }

      // Kiểm tra người gọi API có phải Chủ Kênh sở hữu community_id này không
      const { data: targetComm } = await adminClient
        .from("communities")
        .select("creator_id")
        .eq("id", community_id)
        .single();

      if (!targetComm || targetComm.creator_id !== user.id) {
        return NextResponse.json(
          { error: "🚫 Chỉ Chủ Kênh sở hữu Cộng đồng mới có quyền kick hội viên" },
          { status: 403 }
        );
      }

      const { error: kickErr } = await adminClient
        .from("community_members")
        .delete()
        .eq("community_id", community_id)
        .eq("user_id", target_user_id);

      if (kickErr) {
        return NextResponse.json({ error: kickErr.message }, { status: 500 });
      }

      return NextResponse.json({ success: true, message: "❌ Đã kick hội viên ra khỏi Cộng đồng thành công!" });
    }

    // 1. NGĂN CHẶN CHỦ KÊNH GIA NHẬP CỘNG ĐỒNG CỦA KÊNH KHÁC
    const { data: ownCommunity } = await adminClient
      .from("communities")
      .select("id, name")
      .eq("creator_id", user.id)
      .maybeSingle();

    if (ownCommunity) {
      if (ownCommunity.id === community_id) {
        return NextResponse.json({ success: true, message: "Bạn là Chủ Kênh của Cộng đồng này!" });
      }
      return NextResponse.json(
        { error: "🚫 Bạn là Chủ Kênh! Chủ Kênh không được phép gia nhập Cộng đồng của Kênh khác nhằm đảm bảo thi đua công bằng." },
        { status: 403 }
      );
    }

    // 2. Kiểm tra thêm vai trò trong profiles
    const { data: profile } = await adminClient
      .from("profiles")
      .select("role")
      .eq("id", user.id)
      .maybeSingle();

    if (profile?.role === "creator" || profile?.role === "content_creator") {
      const { data: targetComm } = await adminClient
        .from("communities")
        .select("creator_id")
        .eq("id", community_id)
        .maybeSingle();

      if (targetComm && targetComm.creator_id !== user.id) {
        return NextResponse.json(
          { error: "🚫 Bạn là Chủ Kênh! Chủ Kênh không được phép gia nhập Cộng đồng của Kênh khác nhằm đảm bảo thi đua công bằng." },
          { status: 403 }
        );
      }
    }

    // Tham gia Cộng đồng mới (Độc giả được tự do gia nhập nhiều Cộng đồng)
    const { error: joinErr } = await adminClient
      .from("community_members")
      .upsert({
        community_id,
        user_id: user.id,
        role: "member",
      }, { onConflict: "community_id,user_id" });

    if (joinErr) {
      return NextResponse.json({ error: joinErr.message }, { status: 500 });
    }

    return NextResponse.json({ success: true, message: "Gia nhập Cộng đồng thành công!" });
  } catch (err: any) {
    console.error("[POST Join Community Error]:", err);
    return NextResponse.json({ error: err.message || "Lỗi máy chủ" }, { status: 500 });
  }
}
