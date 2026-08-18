import { NextRequest, NextResponse } from "next/server";
import { createAdminClient } from "@/lib/supabase/admin";

export async function POST(request: NextRequest) {
  try {
    const body = await request.json();
    const {
      action,
      id,
      lesson_id,
      questions,
      target_seconds,
      question_text,
      options,
      correct_option_index,
      timestamp_seconds,
      order_index,
    } = body;

    const adminClient = createAdminClient();

    // 1. NẠP HÀNG LOẠT CÂU HỎI (Nộp Excel / Batch Insert)
    if (action === "batch_insert" || Array.isArray(questions)) {
      const qList = Array.isArray(questions) ? questions : [];
      if (!lesson_id || qList.length === 0) {
        return NextResponse.json({ error: "Thiếu lesson_id hoặc danh sách câu hỏi" }, { status: 400 });
      }

      console.log(`[QUIZ API] ==========================================`);
      console.log(`[QUIZ API] 📥 NẠP BỘ CÂU HỎI VÀO CSDL (EXCEL / BATCH INSERT)`);
      console.log(`[QUIZ API] 📝 Lesson ID: ${lesson_id}`);
      console.log(`[QUIZ API] ⏱️ Mốc thời gian gán: ${target_seconds !== undefined ? `${target_seconds}s` : "Theo từng câu"}`);
      console.log(`[QUIZ API] 📊 Số lượng nạp: ${qList.length} câu hỏi`);

      qList.forEach((q: any, idx: number) => {
        const correctLetter = String.fromCharCode(65 + (q.correct_option_index || 0));
        console.log(`[QUIZ API]   ${idx + 1}. "${q.question_text}" | Đáp án đúng: [${correctLetter}] | Mốc: ${q.timestamp_seconds ?? target_seconds ?? 0}s`);
      });

      const payload = qList.map((q: any, idx: number) => ({
        lesson_id,
        question_text: q.question_text?.trim() || "",
        options: Array.isArray(q.options) ? q.options : [],
        correct_option_index: typeof q.correct_option_index === "number" ? q.correct_option_index : 0,
        timestamp_seconds: typeof q.timestamp_seconds === "number" ? q.timestamp_seconds : (target_seconds ?? null),
        order_index: typeof q.order_index === "number" ? q.order_index : (idx + 1),
      }));

      const { data, error } = await adminClient
        .from("quiz_questions")
        .insert(payload)
        .select();

      if (error) {
        console.error(`[QUIZ API] ❌ Lỗi insert vào bảng quiz_questions:`, error.message);
        return NextResponse.json({ error: error.message }, { status: 500 });
      }

      console.log(`[QUIZ API] ✅ ĐÃ LƯU THÀNH CÔNG ${data?.length || 0} CÂU HỎI VÀO CSDL SUPABASE!`);
      console.log(`[QUIZ API] ==========================================`);
      return NextResponse.json({ success: true, data });
    }

    // 2. TẠO CÂU HỎI ĐƠN LẺ THỦ CÔNG
    if (action === "create") {
      if (!lesson_id || !question_text) {
        return NextResponse.json({ error: "Thiếu lesson_id hoặc question_text" }, { status: 400 });
      }

      console.log(`[QUIZ API] ➕ TẠO CÂU HỎI MỚI VÀO CSDL:`);
      console.log(`[QUIZ API] 📝 Lesson ID: ${lesson_id}`);
      console.log(`[QUIZ API] ⏱️ Mốc: ${timestamp_seconds}s | Câu hỏi: "${question_text}"`);
      console.log(`[QUIZ API] 🔘 Đáp án đúng: Index ${correct_option_index} (${options?.[correct_option_index] || ""})`);

      const { data, error } = await adminClient
        .from("quiz_questions")
        .insert({
          lesson_id,
          question_text: question_text.trim(),
          options: Array.isArray(options) ? options : [],
          correct_option_index: typeof correct_option_index === "number" ? correct_option_index : 0,
          timestamp_seconds: typeof timestamp_seconds === "number" ? timestamp_seconds : null,
          order_index: typeof order_index === "number" ? order_index : 1,
        })
        .select()
        .single();

      if (error) {
        console.error(`[QUIZ API] ❌ Lỗi tạo câu hỏi:`, error.message);
        return NextResponse.json({ error: error.message }, { status: 500 });
      }

      console.log(`[QUIZ API] ✅ Đã tạo câu hỏi thành công vào CSDL. ID: ${data.id}`);
      return NextResponse.json({ success: true, data });
    }

    // 3. CẬP NHẬT CÂU HỎI
    if (action === "update") {
      if (!id) {
        return NextResponse.json({ error: "Thiếu question ID" }, { status: 400 });
      }

      console.log(`[QUIZ API] ✏️ CẬP NHẬT CÂU HỎI ID: ${id}`);
      console.log(`[QUIZ API] 📝 Nội dung mới: "${question_text}"`);

      const updateData: any = {};
      if (question_text !== undefined) updateData.question_text = question_text.trim();
      if (options !== undefined) updateData.options = options;
      if (correct_option_index !== undefined) updateData.correct_option_index = correct_option_index;
      if (timestamp_seconds !== undefined) updateData.timestamp_seconds = timestamp_seconds;

      const { data, error } = await adminClient
        .from("quiz_questions")
        .update(updateData)
        .eq("id", id)
        .select()
        .single();

      if (error) {
        console.error(`[QUIZ API] ❌ Lỗi cập nhật câu hỏi:`, error.message);
        return NextResponse.json({ error: error.message }, { status: 500 });
      }

      console.log(`[QUIZ API] ✅ Đã cập nhật thành công câu hỏi ${id} trong CSDL!`);
      return NextResponse.json({ success: true, data });
    }

    // 4. GÁN MỐC THỜI GIAN CHO CÂU HỎI
    if (action === "assign_timestamp") {
      if (!id) {
        return NextResponse.json({ error: "Thiếu question ID" }, { status: 400 });
      }

      console.log(`[QUIZ API] 📌 GÁN MỐC THỜI GIAN: Câu hỏi ${id} -> Mốc ${timestamp_seconds}s`);

      const { data, error } = await adminClient
        .from("quiz_questions")
        .update({ timestamp_seconds })
        .eq("id", id)
        .select()
        .single();

      if (error) {
        console.error(`[QUIZ API] ❌ Lỗi gán mốc:`, error.message);
        return NextResponse.json({ error: error.message }, { status: 500 });
      }

      console.log(`[QUIZ API] ✅ Đã gán mốc ${timestamp_seconds}s thành công cho câu hỏi ${id}!`);
      return NextResponse.json({ success: true, data });
    }

    // 5. XÓA CÂU HỎI (ĐƠN LẺ HOẶC THEO DANH SÁCH IDS)
    if (action === "delete") {
      const idsToDelete = Array.isArray(body.ids) ? body.ids : (id ? [id] : []);
      if (idsToDelete.length === 0) {
        return NextResponse.json({ error: "Thiếu question ID(s)" }, { status: 400 });
      }

      console.log(`[QUIZ API] 🗑️ XÓA CÂU HỎI KHỎI CSDL: [${idsToDelete.join(", ")}]`);

      const { error } = await adminClient
        .from("quiz_questions")
        .delete()
        .in("id", idsToDelete);

      if (error) {
        console.error(`[QUIZ API] ❌ Lỗi xóa câu hỏi:`, error.message);
        return NextResponse.json({ error: error.message }, { status: 500 });
      }

      console.log(`[QUIZ API] ✅ Đã xóa ${idsToDelete.length} câu hỏi khỏi CSDL Supabase thành công!`);
      return NextResponse.json({ success: true });
    }

    return NextResponse.json({ error: "Action không hợp lệ" }, { status: 400 });
  } catch (err: any) {
    console.error("[QUIZ API Error]:", err);
    return NextResponse.json({ error: err.message || "Lỗi máy chủ" }, { status: 500 });
  }
}
