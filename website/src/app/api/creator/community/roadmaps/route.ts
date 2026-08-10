import { NextRequest, NextResponse } from "next/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { createClient } from "@/lib/supabase/server";

export async function GET(request: NextRequest) {
  try {
    const { searchParams } = new URL(request.url);
    const communityId = searchParams.get("community_id");

    const supabaseServer = await createClient();
    const { data: { user } } = await supabaseServer.auth.getUser();

    const adminClient = createAdminClient();

    let commId = communityId;
    if (!commId && user) {
      const { data: comm } = await adminClient
        .from("communities")
        .select("id")
        .eq("creator_id", user.id)
        .maybeSingle();
      commId = comm?.id || null;
    }

    if (!commId) {
      return NextResponse.json({ roadmaps: [] });
    }

    // Lấy danh sách Lộ trình học
    const { data: roadmaps, error: roadErr } = await adminClient
      .from("community_roadmaps")
      .select("*")
      .eq("community_id", commId)
      .order("created_at", { ascending: true });

    if (roadErr) {
      console.error("[GET Community Roadmaps Query Error]:", roadErr);
      return NextResponse.json({ roadmaps: [], error: roadErr.message });
    }

    return NextResponse.json({ roadmaps: roadmaps || [] });
  } catch (err: any) {
    console.error("[GET Community Roadmaps Error]:", err);
    return NextResponse.json({ error: err.message || "Lỗi tải lộ trình" }, { status: 500 });
  }
}

export async function POST(request: NextRequest) {
  try {
    const body = await request.json();
    const { title, description, unlock_type, prerequisite_roadmap_id } = body;

    const supabaseServer = await createClient();
    const { data: { user } } = await supabaseServer.auth.getUser();

    if (!user) {
      return NextResponse.json({ error: "Bạn chưa đăng nhập" }, { status: 401 });
    }

    if (!title || !title.trim()) {
      return NextResponse.json({ error: "Vui lòng nhập tên Lộ trình" }, { status: 400 });
    }

    const adminClient = createAdminClient();

    const { data: community } = await adminClient
      .from("communities")
      .select("id")
      .eq("creator_id", user.id)
      .maybeSingle();

    if (!community) {
      return NextResponse.json({ error: "Bạn chưa tạo Cộng đồng Kênh. Vui lòng vào Thiết lập Cộng đồng để tạo trước!" }, { status: 400 });
    }

    const { data: roadmap, error } = await adminClient
      .from("community_roadmaps")
      .insert({
        community_id: community.id,
        title: title.trim(),
        description: description || "",
        unlock_type: unlock_type === "sequential" ? "sequential" : "parallel",
        prerequisite_roadmap_id: unlock_type === "sequential" ? prerequisite_roadmap_id || null : null,
      })
      .select()
      .single();

    if (error || !roadmap) {
      console.error("[Insert Roadmap Error]:", error);
      return NextResponse.json({ error: error?.message || "Không thể tạo Lộ trình" }, { status: 500 });
    }

    return NextResponse.json({ success: true, roadmap });
  } catch (err: any) {
    console.error("[POST Community Roadmap Error]:", err);
    return NextResponse.json({ error: err.message || "Lỗi máy chủ" }, { status: 500 });
  }
}

export async function PUT(request: NextRequest) {
  try {
    const body = await request.json();
    const { id, title, description, unlock_type, prerequisite_roadmap_id, order_index } = body;

    const supabaseServer = await createClient();
    const { data: { user } } = await supabaseServer.auth.getUser();

    if (!user) {
      return NextResponse.json({ error: "Bạn chưa đăng nhập" }, { status: 401 });
    }

    if (!id) {
      return NextResponse.json({ error: "Thiếu ID Lộ trình" }, { status: 400 });
    }

    if (!title || !title.trim()) {
      return NextResponse.json({ error: "Vui lòng nhập tên Lộ trình" }, { status: 400 });
    }

    const adminClient = createAdminClient();

    const updatePayload: any = {
      title: title.trim(),
      description: description || "",
      unlock_type: unlock_type === "sequential" ? "sequential" : "parallel",
      prerequisite_roadmap_id: unlock_type === "sequential" ? prerequisite_roadmap_id || null : null,
    };

    if (typeof order_index === "number") {
      updatePayload.order_index = order_index;
    }

    const { data: roadmap, error } = await adminClient
      .from("community_roadmaps")
      .update(updatePayload)
      .eq("id", id)
      .select()
      .single();

    if (error || !roadmap) {
      console.error("[Update Roadmap Error]:", error);
      return NextResponse.json({ error: error?.message || "Không thể cập nhật Lộ trình" }, { status: 500 });
    }

    return NextResponse.json({ success: true, roadmap });
  } catch (err: any) {
    console.error("[PUT Community Roadmap Error]:", err);
    return NextResponse.json({ error: err.message || "Lỗi máy chủ" }, { status: 500 });
  }
}

export async function DELETE(request: NextRequest) {
  try {
    const { searchParams } = new URL(request.url);
    const roadmapId = searchParams.get("roadmap_id");

    if (!roadmapId) {
      return NextResponse.json({ error: "Thiếu roadmap_id" }, { status: 400 });
    }

    const adminClient = createAdminClient();
    const { error } = await adminClient
      .from("community_roadmaps")
      .delete()
      .eq("id", roadmapId);

    if (error) {
      return NextResponse.json({ error: error.message }, { status: 500 });
    }

    return NextResponse.json({ success: true });
  } catch (err: any) {
    return NextResponse.json({ error: err.message || "Lỗi xóa lộ trình" }, { status: 500 });
  }
}
