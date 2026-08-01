import { NextResponse } from "next/server";
import { createClient } from "@/lib/supabase/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { evaluateTopicProposal } from "@/lib/gemini";

export async function POST(req: Request) {
  try {
    const supabase = await createClient();
    const { data: { user } } = await supabase.auth.getUser();

    if (!user) {
      return NextResponse.json({ error: "Chưa đăng nhập" }, { status: 401 });
    }

    const { name, parent_topic_id, lesson_title, lesson_description } = await req.json();

    if (!name || typeof name !== "string" || !name.trim()) {
      return NextResponse.json({ error: "Tên Chủ đề không được để trống" }, { status: 400 });
    }

    const cleanName = name.trim();
    const adminClient = createAdminClient();

    // 1. Kiểm tra xem tên Topic này đã có trong hệ thống chưa (không phân biệt hoa/thường)
    const { data: existingTopics } = await adminClient
      .from("topics")
      .select("id, name, parent_topic_id")
      .ilike("name", cleanName);

    if (existingTopics && existingTopics.length > 0) {
      const matched = existingTopics[0];
      return NextResponse.json({
        exists: true,
        topic: matched,
        message: `⚠️ Chủ đề "${matched.name}" đã tồn tại trong hệ thống. Hệ thống khuyên bạn nên sử dụng Chủ đề đã có này!`,
      });
    }

    // Lấy tên Topic cha nếu có
    let parentTopicName: string | null = null;
    if (parent_topic_id) {
      const { data: parent } = await adminClient
        .from("topics")
        .select("name")
        .eq("id", parent_topic_id)
        .single();
      if (parent) parentTopicName = parent.name;
    }

    // 2. Thử gọi AI đánh giá (không làm gián đoạn việc tải lên nếu AI bận hoặc lỗi)
    let modResult = {
      score: 75,
      reason: "Tự động chấp nhận khi tải lên bài học",
      is_approved: true,
    };

    try {
      const aiEval = await evaluateTopicProposal(
        cleanName,
        parentTopicName,
        lesson_title,
        lesson_description
      );
      if (aiEval) {
        modResult = aiEval;
      }
    } catch (aiErr) {
      console.warn("[Topic Suggest Route] AI evaluation skipped or failed:", aiErr);
    }

    // 3. Tạo Topic trong CSDL (Dùng adminClient để bypass RLS policy trên server)
    const { data: newTopic, error: insertErr } = await adminClient
      .from("topics")
      .insert({
        name: cleanName,
        parent_topic_id: parent_topic_id || null,
      })
      .select("*")
      .single();

    if (insertErr) {
      return NextResponse.json({ error: "Lỗi tạo Chủ đề: " + insertErr.message }, { status: 500 });
    }

    return NextResponse.json({
      success: true,
      topic: newTopic,
      ai_result: modResult,
      message: modResult.is_approved
        ? `🎉 Chủ đề mới "${cleanName}" đã được ghi nhận và phê duyệt thành công!`
        : `⏳ Chủ đề mới "${cleanName}" đã được ghi nhận dạng Chờ Duyệt. Bài đọc vẫn được tải lên bình thường!`,
    });
  } catch (err: any) {
    return NextResponse.json({ error: err.message || "Lỗi máy chủ" }, { status: 500 });
  }
}
