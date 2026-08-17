import { createClient } from "@/lib/supabase/server";
import { NextResponse } from "next/server";
import { objectsToCSV } from "@/lib/utils/csv";

/**
 * API xuất dữ liệu user_interaction_logs ra file CSV đầy đủ (Admin only)
 * Xuất toàn bộ các cột đặc trưng ML/AI phục vụ huấn luyện (Retrain) mô hình Recommendation
 * GET /api/admin/export-csv?from=2024-01-01&to=2024-12-31&type=listen
 */
export async function GET(request: Request) {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) return NextResponse.json({ error: "Chưa đăng nhập" }, { status: 401 });

  const { data: profile } = await supabase.from("profiles").select("role").eq("id", user.id).single();
  if (profile?.role !== "admin") return NextResponse.json({ error: "Không có quyền truy cập" }, { status: 403 });

  const { searchParams } = new URL(request.url);
  const from = searchParams.get("from");
  const to = searchParams.get("to");
  const type = searchParams.get("type");

  // Query dữ liệu tương tác kèm thông tin liên kết
  let query = supabase
    .from("user_interaction_logs")
    .select("*, profiles!user_interaction_logs_user_id_fkey(username, full_name), lessons!user_interaction_logs_lesson_id_fkey(title, topic_id)")
    .order("created_at", { ascending: false })
    .limit(20000);

  if (from) query = query.gte("created_at", `${from}T00:00:00.000Z`);
  if (to) query = query.lte("created_at", `${to}T23:59:59.999Z`);
  if (type) query = query.eq("interaction_type", type);

  const { data, error } = await query;

  if (error) return NextResponse.json({ error: error.message }, { status: 400 });

  // Tách bạch chi tiết 100% các cột đặc trưng JSONB ra từng cột CSV độc lập
  const flatData = (data || []).map((row: any) => {
    const raw = (typeof row.interaction_data === "object" && row.interaction_data !== null)
      ? row.interaction_data
      : {};

    const sourceTopicId = raw.source_topic_id ?? row.lessons?.topic_id ?? "";
    const parentTopicId = raw.parent_topic_id ?? "";
    const nextAudioId = raw.next_audio ?? raw.next_audio_id ?? "";
    const nextTopicId = raw.next_topic_id ?? raw.next_audio_topic_id ?? "";
    const recommendedTopicId = raw.recommended_topic_id ?? nextTopicId ?? "";
    const targetTopicGroup = raw.target_topic_group ?? raw.next_parent_topic_id ?? "";

    return {
      log_id: row.id,
      created_at: row.created_at,
      user_id: row.user_id,
      username: row.profiles?.username || "",
      full_name: row.profiles?.full_name || "",
      interaction_type: row.interaction_type,
      
      // Thông tin Audio & Chủ đề nguồn (Source Audio / Topic)
      lesson_id: row.lesson_id,
      lesson_title: row.lessons?.title || "",
      source_topic_id: sourceTopicId,
      source_topic_name: raw.source_topic_name || "",
      parent_topic_id: parentTopicId,

      // Thông tin Audio & Chủ đề kế tiếp / được đề xuất (Next Audio / Target Topic)
      next_audio_id: nextAudioId,
      next_topic_id: nextTopicId,
      next_topic_name: raw.next_topic_name || "",
      next_parent_topic_id: raw.next_parent_topic_id || targetTopicGroup,
      recommended_topic_id: recommendedTopicId,
      target_topic_group: targetTopicGroup,
      is_same_group: raw.is_same_group ?? "",
      is_related_group: raw.is_related_group ?? "",

      // Các chỉ số hành vi & tiến trình nghe
      listened_seconds: raw.listened_seconds ?? 0,
      total_seconds: raw.total_seconds ?? 0,
      completion_ratio: raw.completion_ratio ?? raw.source_completion_rate ?? 0,
      source_completion_rate: raw.source_completion_rate ?? raw.completion_ratio ?? 0,
      playback_speed: raw.playback_speed ?? 1.0,
      source_listen_count_norm: raw.source_listen_count_norm ?? 0.75,
      source_avg_pause_count: raw.source_avg_pause_count ?? 0,
      source_replay_count_norm: raw.source_replay_count_norm ?? 0,
      source_quiz_accuracy: raw.source_quiz_accuracy ?? 0,
      source_playlist_adds_norm: raw.source_playlist_adds_norm ?? 0,

      // Đặc trưng người dùng (User Demographics & Habits)
      user_total_topics_explored: raw.user_total_topics_explored ?? 0,
      user_total_lessons_completed: raw.user_total_lessons_completed ?? 0,
      user_active_days: raw.user_active_days ?? 0,
      session_time_dominant: raw.session_time_dominant || "",
      day_of_week_dominant: raw.day_of_week_dominant || "",
      transition_trigger: raw.transition_trigger || raw.source || "",

      // JSON nguyên bản để đối chiếu
      raw_interaction_data: JSON.stringify(raw),
    };
  });

  const columns = [
    { key: "log_id", header: "Log ID" },
    { key: "created_at", header: "Thời gian (UTC)" },
    { key: "user_id", header: "User ID" },
    { key: "username", header: "Username" },
    { key: "full_name", header: "Họ và Tên" },
    { key: "interaction_type", header: "Loại tương tác" },

    { key: "lesson_id", header: "Lesson ID (Nguồn)" },
    { key: "lesson_title", header: "Tên bài học (Nguồn)" },
    { key: "source_topic_id", header: "Topic ID Nguồn" },
    { key: "source_topic_name", header: "Tên Chủ Đề Nguồn" },
    { key: "parent_topic_id", header: "Nhóm Chủ Đề Cha Nguồn" },

    { key: "next_audio_id", header: "Next Audio ID (Kế tiếp)" },
    { key: "next_topic_id", header: "Next Topic ID" },
    { key: "next_topic_name", header: "Next Topic Name" },
    { key: "next_parent_topic_id", header: "Next Parent Topic ID" },
    { key: "recommended_topic_id", header: "Recommended Topic ID" },
    { key: "target_topic_group", header: "Target Topic Group" },
    { key: "is_same_group", header: "is_same_group" },
    { key: "is_related_group", header: "is_related_group" },

    { key: "listened_seconds", header: "Số giây đã nghe" },
    { key: "total_seconds", header: "Tổng thời lượng (s)" },
    { key: "completion_ratio", header: "Tỉ lệ hoàn thành" },
    { key: "source_completion_rate", header: "source_completion_rate" },
    { key: "playback_speed", header: "Tốc độ phát" },
    { key: "source_listen_count_norm", header: "source_listen_count_norm" },
    { key: "source_avg_pause_count", header: "source_avg_pause_count" },
    { key: "source_replay_count_norm", header: "source_replay_count_norm" },
    { key: "source_quiz_accuracy", header: "source_quiz_accuracy" },
    { key: "source_playlist_adds_norm", header: "source_playlist_adds_norm" },

    { key: "user_total_topics_explored", header: "user_total_topics_explored" },
    { key: "user_total_lessons_completed", header: "user_total_lessons_completed" },
    { key: "user_active_days", header: "user_active_days" },
    { key: "session_time_dominant", header: "session_time_dominant" },
    { key: "day_of_week_dominant", header: "day_of_week_dominant" },
    { key: "transition_trigger", header: "Phương thức kích hoạt" },
    { key: "raw_interaction_data", header: "Dữ liệu JSON Gốc" },
  ];

  const csv = objectsToCSV(flatData, columns);

  // Binary UTF-8 BOM byte sequence (0xEF, 0xBB, 0xBF) cho Microsoft Excel / Google Sheets
  const bomBuffer = Buffer.from([0xef, 0xbb, 0xbf]);
  const csvBuffer = Buffer.from(csv, "utf-8");
  const finalBuffer = Buffer.concat([bomBuffer, csvBuffer]);

  return new NextResponse(finalBuffer, {
    headers: {
      "Content-Type": "text/csv; charset=utf-8",
      "Content-Disposition": `attachment; filename="user_interactions_dataset_${new Date().toISOString().split("T")[0]}.csv"`,
    },
  });
}
