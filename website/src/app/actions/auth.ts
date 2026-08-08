"use server";

import { createClient } from "@/lib/supabase/server";
import { redirect } from "next/navigation";
import { headers } from "next/headers";

async function getOrigin() {
  const headersList = await headers();
  const host = headersList.get("x-forwarded-host") || headersList.get("host");
  const protocol = headersList.get("x-forwarded-proto") || (host?.includes("localhost") ? "http" : "https");

  if (process.env.NEXT_PUBLIC_APP_URL) {
    return process.env.NEXT_PUBLIC_APP_URL.replace(/\/$/, "");
  }

  if (host) {
    return `${protocol}://${host}`;
  }

  return "http://localhost:3000";
}

/**
 * Server Action — Đăng nhập (hỗ trợ email hoặc username)
 */
export async function loginAction(formData: FormData) {
  const supabase = await createClient();
  const identifier = (formData.get("identifier") as string)?.trim();
  const password = formData.get("password") as string;

  console.log("[LOGIN] === Start ===");
  console.log("[LOGIN] Identifier:", identifier);

  if (!identifier || !password) {
    return { error: "Vui lòng nhập email/username và mật khẩu" };
  }

  // Dùng admin client để tra cứu (bypass RLS — user chưa đăng nhập)
  const { createAdminClient } = await import("@/lib/supabase/admin");
  const admin = createAdminClient();

  // Nếu input không chứa @ → coi là username, tìm email tương ứng
  let email = identifier;
  if (!identifier.includes("@")) {
    console.log("[LOGIN] Mode: username lookup");
    const { data: profile, error: profileErr } = await admin
      .from("profiles")
      .select("id")
      .eq("username", identifier)
      .maybeSingle();

    console.log("[LOGIN] Profile lookup result:", JSON.stringify(profile));
    console.log("[LOGIN] Profile lookup error:", JSON.stringify(profileErr));

    if (!profile) {
      return { error: "Username không tồn tại" };
    }

    const { data: userData, error: userErr } = await admin.auth.admin.getUserById(profile.id);
    console.log("[LOGIN] getUserById email:", userData?.user?.email);
    console.log("[LOGIN] getUserById error:", JSON.stringify(userErr));

    if (!userData?.user?.email) {
      return { error: "Không tìm thấy email cho username này" };
    }
    email = userData.user.email;
  } else {
    // Nếu input là email, kiểm tra xem có khớp với contact_email trong profiles không
    console.log("[LOGIN] Mode: email/contact_email lookup");
    const { data: profileByContactEmail } = await admin
      .from("profiles")
      .select("id")
      .eq("contact_email", identifier)
      .maybeSingle();

    if (profileByContactEmail) {
      const { data: userData } = await admin.auth.admin.getUserById(profileByContactEmail.id);
      if (userData?.user?.email) {
        email = userData.user.email;
        console.log("[LOGIN] Found internal auth email from contact_email:", email);
      }
    }
  }

  console.log("[LOGIN] Attempting signIn with email:", email);
  const { data: signInData, error } = await supabase.auth.signInWithPassword({ email, password });
  console.log("[LOGIN] signIn result:", JSON.stringify({ user: signInData?.user?.id, session: !!signInData?.session }));
  console.log("[LOGIN] signIn error:", JSON.stringify(error));

  if (error) {
    if (error.message.includes("Invalid login credentials")) {
      return { error: "Email/username hoặc mật khẩu không đúng" };
    }
    if (error.message.includes("Email not confirmed")) {
      return { error: "Email chưa được xác thực. Vui lòng kiểm tra hộp thư." };
    }
    return { error: error.message };
  }

  // Kiểm tra tài khoản có bị khóa hoặc chưa được cấp quyền trên Web không
  const loggedInUser = signInData?.user;
  if (loggedInUser) {
    const { data: profile } = await supabase
      .from("profiles")
      .select("role, is_active")
      .eq("id", loggedInUser.id)
      .maybeSingle();

    if (profile && !profile.is_active) {
      await supabase.auth.signOut();
      return { error: "Tài khoản đã bị vô hiệu hóa. Liên hệ quản trị viên." };
    }

    const allowedRoles = ["admin", "content_creator", "content_reviewer"];
    if (!profile || !allowedRoles.includes(profile.role)) {
      await supabase.auth.signOut();
      return { error: "Tài khoản của bạn chưa được cấp quyền truy cập Website. Vui lòng nộp đơn ứng tuyển và chờ Admin phê duyệt." };
    }
  }

  console.log("[LOGIN] === Success, redirecting ===");
  redirect("/overview");
}

/**
 * Server Action — Đăng xuất
 */
export async function logoutAction() {
  const supabase = await createClient();
  await supabase.auth.signOut();
  redirect("/login");
}

/**
 * Server Action — Quên mật khẩu
 */
export async function forgotPasswordAction(formData: FormData) {
  const supabase = await createClient();
  const email = (formData.get("email") as string)?.trim();

  if (!email) {
    return { error: "Vui lòng nhập địa chỉ email" };
  }

  // Tra cứu thông tin người dùng qua admin client để kiểm tra quyền hạn trước khi gửi mail
  const { createAdminClient } = await import("@/lib/supabase/admin");
  const { sendResetPasswordEmail } = await import("@/lib/email");
  const admin = createAdminClient();

  // 1. Tìm user trong profiles theo contact_email
  const { data: profile } = await admin
    .from("profiles")
    .select("id, role, is_active, contact_email")
    .eq("contact_email", email)
    .maybeSingle();

  let targetUserId = profile?.id;
  let userAuthEmail = "";

  if (targetUserId) {
    const { data: userData } = await admin.auth.admin.getUserById(targetUserId);
    userAuthEmail = userData?.user?.email || "";
  } else {
    // Fallback: Tìm kiếm trong auth.users nếu người dùng nhập trực tiếp auth email
    const { data: usersList } = await admin.auth.admin.listUsers();
    const foundUser = usersList?.users?.find(
      (u) => u.email?.toLowerCase() === email.toLowerCase()
    );

    if (foundUser) {
      targetUserId = foundUser.id;
      userAuthEmail = foundUser.email || "";
    }
  }

  if (!targetUserId || !userAuthEmail) {
    return { error: "Email này chưa có tài khoản trên hệ thống hoặc chưa được cấp quyền đăng nhập." };
  }

  // 2. Tra cứu role chính xác của user
  const { data: targetProfile } = await admin
    .from("profiles")
    .select("role, is_active")
    .eq("id", targetUserId)
    .maybeSingle();

  const allowedRoles = ["admin", "content_creator", "content_reviewer"];
  if (!targetProfile || !allowedRoles.includes(targetProfile.role)) {
    return {
      error: "Tài khoản của bạn chưa được cấp quyền truy cập Website. Vui lòng nộp đơn ứng tuyển và chờ Admin phê duyệt.",
    };
  }

  if (!targetProfile.is_active) {
    return { error: "Tài khoản của bạn đã bị vô hiệu hóa. Liên hệ quản trị viên." };
  }

  const origin = await getOrigin();
  const redirectTo = `${origin}/auth/callback?type=recovery&next=/reset-password`;

  try {
    // Sinh link recovery an toàn thông qua admin client
    const { data: linkData, error: linkError } = await admin.auth.admin.generateLink({
      type: "recovery",
      email: userAuthEmail,
      options: {
        redirectTo,
      },
    });

    if (!linkError && linkData?.properties?.action_link) {
      // Gửi link khôi phục mật khẩu trực tiếp qua hòm thư contact_email bằng Nodemailer
      await sendResetPasswordEmail(email, linkData.properties.action_link);
      return { success: true, message: "Đã gửi link đặt lại mật khẩu. Vui lòng kiểm tra email của bạn." };
    }
  } catch (mailErr) {
    console.error("[ForgotPassword] Error sending recovery link via Nodemailer:", mailErr);
  }

  // Fallback nếu generateLink không được
  const { error } = await supabase.auth.resetPasswordForEmail(userAuthEmail, {
    redirectTo,
  });

  if (error) {
    return { error: error.message };
  }

  return { success: true, message: "Đã gửi link đặt lại mật khẩu. Vui lòng kiểm tra email của bạn." };
}

/**
 * Server Action — Đặt lại mật khẩu mới
 */
export async function resetPasswordAction(formData: FormData) {
  const supabase = await createClient();
  const password = formData.get("password") as string;
  const confirmPassword = formData.get("confirmPassword") as string;

  if (!password || password.length < 6) {
    return { error: "Mật khẩu mới phải có ít nhất 6 ký tự" };
  }

  if (password !== confirmPassword) {
    return { error: "Mật khẩu xác nhận không trùng khớp" };
  }

  const { error } = await supabase.auth.updateUser({
    password: password,
  });

  if (error) {
    const errMessage = error.message.toLowerCase();
    // Khi quên mật khẩu, nếu người dùng nhập lại mật khẩu cũ thì vẫn coi là đổi thành công mà không hiển thị cảnh báo lỗi
    if (
      errMessage.includes("different") ||
      errMessage.includes("same") ||
      errMessage.includes("reuse") ||
      errMessage.includes("trùng")
    ) {
      await supabase.auth.signOut();
      return { success: true, message: "Đặt lại mật khẩu thành công! Vui lòng đăng nhập lại." };
    }
    return { error: error.message };
  }

  // Đăng xuất session phục hồi để bắt buộc người dùng quay về trang đăng nhập với mật khẩu mới
  await supabase.auth.signOut();

  return { success: true, message: "Đặt lại mật khẩu thành công! Vui lòng đăng nhập lại." };
}
