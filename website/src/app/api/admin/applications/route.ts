import { createClient } from "@/lib/supabase/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { sendRoleApplicationResult } from "@/lib/email";
import { NextResponse } from "next/server";

/**
 * API duyệt/từ chối hồ sơ ứng tuyển (Admin only)
 * PUT /api/admin/applications
 */
export async function PUT(request: Request) {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) return NextResponse.json({ error: "Chưa đăng nhập" }, { status: 401 });

  // Kiểm tra quyền admin
  const { data: profile } = await supabase.from("profiles").select("role").eq("id", user.id).single();
  if (profile?.role !== "admin") return NextResponse.json({ error: "Không có quyền" }, { status: 403 });

  const body = await request.json();
  const { appId, userId, approved, requestedRole, reviewNote } = body;

  const adminClient = createAdminClient();

  // Cập nhật trạng thái đơn
  const { error: updateError } = await adminClient
    .from("role_applications")
    .update({
      status: approved ? "approved" : "rejected",
      reviewed_by: user.id,
      review_note: reviewNote || null,
      reviewed_at: new Date().toISOString(),
    })
    .eq("id", appId);

  if (updateError) return NextResponse.json({ error: updateError.message }, { status: 400 });

  // Nếu duyệt: cập nhật role cho user
  if (approved && requestedRole) {
    await adminClient.from("profiles").update({ role: requestedRole }).eq("id", userId);
  }

  // Gửi email thông báo
  try {
    // Lấy email user
    const { data: userData } = await adminClient.auth.admin.getUserById(userId);
    if (userData?.user?.email) {
      await sendRoleApplicationResult(userData.user.email, approved, reviewNote);
    }
  } catch (emailError) {
    console.error("Lỗi gửi email:", emailError);
    // Không return error — vẫn coi là thành công
  }

  // Tạo notification cho user
  await adminClient.from("notifications").insert({
    user_id: userId,
    type: approved ? "system" : "system",
    title: approved ? "Hồ sơ đã được duyệt" : "Hồ sơ bị từ chối",
    body: approved
      ? "Chúc mừng! Hồ sơ cộng tác viên của bạn đã được phê duyệt."
      : `Hồ sơ bị từ chối. ${reviewNote ? "Lý do: " + reviewNote : ""}`,
  });

  return NextResponse.json({ success: true });
}
