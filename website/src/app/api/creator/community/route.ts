import { NextRequest, NextResponse } from "next/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { createClient } from "@/lib/supabase/server";

export async function GET(request: NextRequest) {
  try {
    const { searchParams } = new URL(request.url);
    let creatorId = searchParams.get("creator_id");

    const supabaseServer = await createClient();
    const { data: { user } } = await supabaseServer.auth.getUser();

    if (!creatorId) {
      creatorId = user?.id || null;
    }

    if (!creatorId) {
      return NextResponse.json({ error: "Chưa đăng nhập hoặc thiếu creator_id" }, { status: 401 });
    }

    const adminClient = createAdminClient();

    // 1. Lấy thông tin Cộng đồng của Chủ Kênh
    const { data: community, error: commErr } = await adminClient
      .from("communities")
      .select("*, creator:profiles!communities_creator_id_fkey(full_name, username, avatar_url)")
      .eq("creator_id", creatorId)
      .maybeSingle();

    if (!community) {
      return NextResponse.json({ community: null, members: [], missions: [] });
    }

    // 2. Lấy danh sách thành viên trong Cộng đồng
    const { data: members, error: memErr } = await adminClient
      .from("community_members")
      .select("*, profile:profiles!community_members_user_id_fkey(full_name, username, avatar_url, role)")
      .eq("community_id", community.id)
      .order("points_contributed", { ascending: false });

    if (memErr) {
      console.error("[Get Community Members Error]:", memErr);
    }

    // 3. Lấy danh sách nhiệm vụ / Lộ trình học của Cộng đồng
    const { data: missions, error: missErr } = await adminClient
      .from("community_missions")
      .select("*, lesson:lessons(id, title, audio_url, duration_seconds, is_approved, rejection_reason)")
      .eq("community_id", community.id)
      .order("created_at", { ascending: true });

    if (missErr) {
      console.error("[Get Community Missions Error]:", missErr);
    }

    return NextResponse.json({
      community,
      members: members || [],
      missions: missions || [],
    });
  } catch (err: any) {
    console.error("[GET Creator Community Error]:", err);
    return NextResponse.json({ error: err.message || "Lỗi lấy dữ liệu cộng đồng" }, { status: 500 });
  }
}

export async function POST(request: NextRequest) {
  try {
    const body = await request.json();
    const { name, description, logo_url, banner_url, is_recruiting, category } = body;

    const supabaseServer = await createClient();
    const { data: { user } } = await supabaseServer.auth.getUser();

    if (!user) {
      return NextResponse.json({ error: "Bạn chưa đăng nhập" }, { status: 401 });
    }

    if (!name || !name.trim()) {
      return NextResponse.json({ error: "Vui lòng nhập tên Cộng đồng" }, { status: 400 });
    }

    const adminClient = createAdminClient();
    const slug = name.trim().toLowerCase().replace(/[^a-z0-9]/g, "-") + "-" + Date.now().toString().slice(-4);

    // Upsert thông tin Cộng đồng của Chủ Kênh
    const { data: community, error: upsertErr } = await adminClient
      .from("communities")
      .upsert({
        creator_id: user.id,
        name: name.trim(),
        slug,
        description: description || "",
        logo_url: logo_url || "",
        banner_url: banner_url || "",
        category: category || "General",
        is_recruiting: is_recruiting !== undefined ? Boolean(is_recruiting) : true,
        updated_at: new Date().toISOString(),
      }, { onConflict: "creator_id" })
      .select()
      .single();

    if (upsertErr || !community) {
      console.error("[Upsert Community Error]:", upsertErr);
      return NextResponse.json({ error: upsertErr?.message || "Không thể lưu Cộng đồng" }, { status: 500 });
    }

    // Tự động thêm Chủ Kênh vào danh sách thành viên với vai trò Owner
    await adminClient.from("community_members").upsert({
      community_id: community.id,
      user_id: user.id,
      role: "owner",
    }, { onConflict: "user_id" });

    return NextResponse.json({ success: true, community });
  } catch (err: any) {
    console.error("[POST Creator Community Error]:", err);
    return NextResponse.json({ error: err.message || "Lỗi máy chủ" }, { status: 500 });
  }
}

export async function DELETE(request: NextRequest) {
  try {
    const supabaseServer = await createClient();
    const { data: { user } } = await supabaseServer.auth.getUser();

    if (!user) {
      return NextResponse.json({ error: "Bạn chưa đăng nhập" }, { status: 401 });
    }

    const adminClient = createAdminClient();

    // Xóa Cộng đồng của Chủ Kênh (PostgreSQL ON DELETE CASCADE sẽ tự động xóa tất cả members, missions và mission completions liên quan)
    const { error: delErr } = await adminClient
      .from("communities")
      .delete()
      .eq("creator_id", user.id);

    if (delErr) {
      console.error("[DELETE Community Error]:", delErr);
      return NextResponse.json({ error: delErr.message }, { status: 500 });
    }

    return NextResponse.json({
      success: true,
      message: "Đã giải tán Cộng đồng thành công! Tất cả thành viên và dữ liệu liên quan đã được dọn dẹp.",
    });
  } catch (err: any) {
    console.error("[DELETE Creator Community Error]:", err);
    return NextResponse.json({ error: err.message || "Lỗi máy chủ" }, { status: 500 });
  }
}
