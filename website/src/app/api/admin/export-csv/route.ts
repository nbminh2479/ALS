import { createClient } from "@/lib/supabase/server";
import { NextResponse } from "next/server";
import { objectsToCSV } from "@/lib/utils/csv";

/**
 * API xuất dữ liệu user_interaction_logs ra CSV (Admin only)
 * GET /api/admin/export-csv?from=2024-01-01&to=2024-12-31&type=listen
 */
export async function GET(request: Request) {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) return NextResponse.json({ error: "Chưa đăng nhập" }, { status: 401 });

  const { data: profile } = await supabase.from("profiles").select("role").eq("id", user.id).single();
  if (profile?.role !== "admin") return NextResponse.json({ error: "Không có quyền" }, { status: 403 });

  const { searchParams } = new URL(request.url);
  const from = searchParams.get("from");
  const to = searchParams.get("to");
  const type = searchParams.get("type");

  // Query dữ liệu
  let query = supabase
    .from("user_interaction_logs")
    .select("*, profiles!user_interaction_logs_user_id_fkey(username, full_name), lessons!user_interaction_logs_lesson_id_fkey(title, topic_id)")
    .order("created_at", { ascending: false })
    .limit(10000);

  if (from) query = query.gte("created_at", from);
  if (to) query = query.lte("created_at", to);
  if (type) query = query.eq("interaction_type", type);

  const { data, error } = await query;

  if (error) return NextResponse.json({ error: error.message }, { status: 400 });

  // Flatten data cho CSV
  const flatData = (data || []).map((row: any) => ({
    id: row.id,
    user_id: row.user_id,
    username: row.profiles?.username || "",
    full_name: row.profiles?.full_name || "",
    lesson_id: row.lesson_id,
    lesson_title: row.lessons?.title || "",
    topic_id: row.lessons?.topic_id || "",
    interaction_type: row.interaction_type,
    interaction_data: JSON.stringify(row.interaction_data),
    created_at: row.created_at,
  }));

  const csv = objectsToCSV(flatData, [
    { key: "id", header: "Log ID" },
    { key: "user_id", header: "User ID" },
    { key: "username", header: "Username" },
    { key: "full_name", header: "Họ tên" },
    { key: "lesson_id", header: "Lesson ID" },
    { key: "lesson_title", header: "Tên bài học" },
    { key: "topic_id", header: "Topic ID" },
    { key: "interaction_type", header: "Loại tương tác" },
    { key: "interaction_data", header: "Dữ liệu tương tác (JSON)" },
    { key: "created_at", header: "Thời gian" },
  ]);

  // Trả về file CSV chứa binary UTF-8 BOM byte sequence (0xEF, 0xBB, 0xBF)
  // để Excel tự động nhận diện chuẩn định dạng UTF-8 không bị hiển thị 'ï»¿'
  const bomBuffer = Buffer.from([0xef, 0xbb, 0xbf]);
  const csvBuffer = Buffer.from(csv, "utf-8");
  const finalBuffer = Buffer.concat([bomBuffer, csvBuffer]);

  return new NextResponse(finalBuffer, {
    headers: {
      "Content-Type": "text/csv; charset=utf-8",
      "Content-Disposition": `attachment; filename="user_interactions_${new Date().toISOString().split("T")[0]}.csv"`,
    },
  });
}
