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
  const { appId, approved, requestedRole, reviewNote } = body;

  const adminClient = createAdminClient();

  // Fetch application details first
  const { data: application, error: fetchError } = await adminClient
    .from("role_applications")
    .select("*")
    .eq("id", appId)
    .single();

  if (fetchError || !application) {
    return NextResponse.json({ error: "Không tìm thấy đơn ứng tuyển" }, { status: 404 });
  }

  let finalUserId = application.user_id;
  let generatedPassword = undefined;
  let applicantEmail = application.email;
  let autoUsername = undefined;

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

  // Xử lý duyệt
  if (approved) {
    if (!finalUserId && applicantEmail) {
      // Guest application: create new user with internal auth email
      generatedPassword = Math.random().toString(36).slice(-8) + "Aa1@";
      autoUsername = "user" + (application.application_code || Math.floor(100000 + Math.random() * 900000).toString());
      
      const { data: newUser, error: createError } = await adminClient.auth.admin.createUser({
        email: `${autoUsername}@als.internal`,
        password: generatedPassword,
        email_confirm: true,
        user_metadata: {
          full_name: application.full_name || '',
          role: requestedRole,
          username: autoUsername
        }
      });

      if (!createError && newUser?.user) {
        finalUserId = newUser.user.id;
        // Cập nhật user_id cho đơn này
        await adminClient.from("role_applications").update({ user_id: finalUserId }).eq("id", appId);
        
        // Đảm bảo username, full_name, role được cập nhật và contact_email để trống (null)
        // để chủ kênh sau khi đăng nhập sẽ tự cấu hình email cá nhân mong muốn
        await adminClient.from("profiles").update({ 
          username: autoUsername,
          full_name: application.full_name || '',
          role: requestedRole,
          contact_email: null
        }).eq("id", finalUserId);
      } else {
        console.error("Lỗi tạo user mới khi duyệt hồ sơ:", createError);
        return NextResponse.json({ error: "Lỗi hệ thống khi tạo tài khoản: " + (createError?.message || "Không xác định") }, { status: 500 });
      }
    } else if (finalUserId) {
      // Existing user: update role
      await adminClient.from("profiles").update({ role: requestedRole }).eq("id", finalUserId);
      
      // If we don't have email from application, fetch from auth
      if (!applicantEmail) {
        const { data: userData } = await adminClient.auth.admin.getUserById(finalUserId);
        applicantEmail = userData?.user?.email;
      }
    }
  }

  // Gửi email thông báo
  if (applicantEmail) {
    try {
      await sendRoleApplicationResult(applicantEmail, approved, reviewNote, generatedPassword, autoUsername);
    } catch (emailError) {
      console.error("Lỗi gửi email:", emailError);
    }
  }

  // Tạo notification cho user (nếu đã có finalUserId)
  if (finalUserId) {
    await adminClient.from("notifications").insert({
      user_id: finalUserId,
      type: approved ? "system" : "system",
      title: approved ? "Hồ sơ đã được duyệt" : "Hồ sơ bị từ chối",
      body: approved
        ? "Chúc mừng! Hồ sơ cộng tác viên của bạn đã được phê duyệt."
        : `Hồ sơ bị từ chối. ${reviewNote ? "Lý do: " + reviewNote : ""}`,
    });
  }

  return NextResponse.json({ success: true });
}
