import { NextRequest, NextResponse } from "next/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { createClient } from "@/lib/supabase/server";

export async function POST(request: NextRequest) {
  try {
    const body = await request.json();
    const { title, description, lesson_id, quiz_id, deadline, roadmap_id } = body;

    const supabaseServer = await createClient();
    const { data: { user } } = await supabaseServer.auth.getUser();

    if (!user) {
      return NextResponse.json({ error: "Bạn chưa đăng nhập" }, { status: 401 });
    }

    if (!title || !title.trim()) {
      return NextResponse.json({ error: "Vui lòng nhập tiêu đề nhiệm vụ" }, { status: 400 });
    }

    const adminClient = createAdminClient();

    // 1. Kiểm tra xem Chủ Kênh có Cộng đồng chưa
    const { data: community, error: commErr } = await adminClient
      .from("communities")
      .select("id")
      .eq("creator_id", user.id)
      .maybeSingle();

    if (commErr) {
      console.error("[Get Creator Community Error]:", commErr);
      return NextResponse.json({ error: commErr.message || "Lỗi lấy thông tin cộng đồng" }, { status: 500 });
    }

    if (!community) {
      return NextResponse.json(
        { error: "Bạn chưa khởi tạo Cộng đồng của Kênh. Vui lòng vào trang Quản Lý Cộng Đồng để khởi tạo trước khi thêm Audio vào Nhiệm vụ!" },
        { status: 400 }
      );
    }

    // 2. THUẬT TOÁN TÍNH ĐIỂM DURATION-BASED XP + BẮT BUỘC CẤM TUA AUDIO
    let calculatedXP = 50;
    if (lesson_id) {
      const { data: lessonData } = await adminClient
        .from("lessons")
        .select("duration_seconds")
        .eq("id", lesson_id)
        .maybeSingle();

      if (lessonData?.duration_seconds != null) {
        const durSec = Number(lessonData.duration_seconds) || 0;
        if (durSec < 15) {
          calculatedXP = 0;
        } else if (durSec < 60) {
          calculatedXP = 10;
        } else {
          calculatedXP = Math.round(durSec * 1.9);
        }
      }

      // Bắt buộc bật Cấm Tua Audio (is_seek_disabled = true) cho tất cả bài học gắn vào Chặng Lộ trình
      await adminClient
        .from("lessons")
        .update({ is_seek_disabled: true })
        .eq("id", lesson_id);
    }

    // 3. Tạo nhiệm vụ học tập / Chặng Lộ trình mới với XP chuẩn thuật toán
    const { data: mission, error: insertErr } = await adminClient
      .from("community_missions")
      .insert({
        community_id: community.id,
        roadmap_id: roadmap_id || null,
        lesson_id: lesson_id || null,
        quiz_id: quiz_id || null,
        title: title.trim(),
        description: description || "",
        points_reward: calculatedXP,
        deadline: deadline || null,
        is_mandatory: true,
      })
      .select()
      .single();

    if (insertErr || !mission) {
      console.error("[Insert Community Mission Error]:", insertErr);
      return NextResponse.json({ error: insertErr?.message || "Lỗi giao nhiệm vụ" }, { status: 500 });
    }

    return NextResponse.json({ success: true, mission, calculated_xp: calculatedXP });
  } catch (err: any) {
    console.error("[POST Community Mission Error]:", err);
    return NextResponse.json({ error: err.message || "Lỗi máy chủ" }, { status: 500 });
  }
}

export async function GET(request: NextRequest) {
  try {
    const { searchParams } = new URL(request.url);
    const communityId = searchParams.get("community_id");

    const adminClient = createAdminClient();
    const { data: missions, error } = await adminClient
      .from("community_missions")
      .select("*, lesson:lessons(id, title, audio_url, duration_seconds)")
      .eq("community_id", communityId)
      .order("created_at", { ascending: true });

    if (error) {
      return NextResponse.json({ error: error.message }, { status: 500 });
    }

    return NextResponse.json({ missions });
  } catch (err: any) {
    return NextResponse.json({ error: err.message || "Lỗi máy chủ" }, { status: 500 });
  }
}

export async function PUT(request: NextRequest) {
  try {
    const body = await request.json();
    const { id, title, description, lesson_id, quiz_id, deadline, roadmap_id, step_order } = body;

    const supabaseServer = await createClient();
    const { data: { user } } = await supabaseServer.auth.getUser();

    if (!user) {
      return NextResponse.json({ error: "Bạn chưa đăng nhập" }, { status: 401 });
    }

    if (!id) {
      return NextResponse.json({ error: "Thiếu ID Nhiệm vụ" }, { status: 400 });
    }

    if (!title || !title.trim()) {
      return NextResponse.json({ error: "Vui lòng nhập tiêu đề nhiệm vụ" }, { status: 400 });
    }

    const adminClient = createAdminClient();

    let calculatedXP = 50;
    if (lesson_id) {
      const { data: lessonData } = await adminClient
        .from("lessons")
        .select("duration_seconds")
        .eq("id", lesson_id)
        .maybeSingle();

      if (lessonData?.duration_seconds != null) {
        const durSec = Number(lessonData.duration_seconds) || 0;
        if (durSec < 15) {
          calculatedXP = 0;
        } else if (durSec < 60) {
          calculatedXP = 10;
        } else {
          calculatedXP = Math.round(durSec * 1.9);
        }
      }

      await adminClient
        .from("lessons")
        .update({ is_seek_disabled: true })
        .eq("id", lesson_id);
    }

    const updatePayload: any = {
      title: title.trim(),
      description: description || "",
      roadmap_id: roadmap_id || null,
      lesson_id: lesson_id || null,
      quiz_id: quiz_id || null,
      deadline: deadline || null,
      points_reward: calculatedXP,
    };

    if (typeof step_order === "number") {
      updatePayload.step_order = step_order;
    }

    const { data: mission, error } = await adminClient
      .from("community_missions")
      .update(updatePayload)
      .eq("id", id)
      .select()
      .single();

    if (error || !mission) {
      console.error("[Update Community Mission Error]:", error);
      return NextResponse.json({ error: error?.message || "Lỗi cập nhật nhiệm vụ" }, { status: 500 });
    }

    return NextResponse.json({ success: true, mission, calculated_xp: calculatedXP });
  } catch (err: any) {
    console.error("[PUT Community Mission Error]:", err);
    return NextResponse.json({ error: err.message || "Lỗi máy chủ" }, { status: 500 });
  }
}

export async function DELETE(request: NextRequest) {
  try {
    const { searchParams } = new URL(request.url);
    const missionId = searchParams.get("mission_id");

    if (!missionId) {
      return NextResponse.json({ error: "Thiếu mission_id" }, { status: 400 });
    }

    const adminClient = createAdminClient();
    const { error } = await adminClient
      .from("community_missions")
      .delete()
      .eq("id", missionId);

    if (error) {
      return NextResponse.json({ error: error.message }, { status: 500 });
    }

    return NextResponse.json({ success: true });
  } catch (err: any) {
    return NextResponse.json({ error: err.message || "Lỗi xóa nhiệm vụ" }, { status: 500 });
  }
}
