"use server";

import { createClient } from "@/lib/supabase/server";
import { redirect } from "next/navigation";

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

  // Kiểm tra tài khoản có bị khóa không
  const { data: { user } } = await supabase.auth.getUser();
  console.log("[LOGIN] getUser:", user?.id);
  if (user) {
    const { data: profile, error: profileCheckErr } = await supabase
      .from("profiles")
      .select("is_active, role")
      .eq("id", user.id)
      .single();

    console.log("[LOGIN] Profile check:", JSON.stringify(profile));
    console.log("[LOGIN] Profile check error:", JSON.stringify(profileCheckErr));

    if (profile && !profile.is_active) {
      await supabase.auth.signOut();
      return { error: "Tài khoản đã bị vô hiệu hóa. Liên hệ quản trị viên." };
    }
  }

  console.log("[LOGIN] === Success, redirecting ===");
  redirect("/overview");
}

/**
 * Server Action — Đăng ký
 */
export async function registerAction(formData: FormData) {
  const supabase = await createClient();
  const email = formData.get("email") as string;
  const username = formData.get("username") as string;
  const password = formData.get("password") as string;

  if (!email || !username || !password) {
    return { error: "Vui lòng nhập đầy đủ thông tin" };
  }

  // Kiểm tra username đã tồn tại chưa
  const { data: existingUser } = await supabase
    .from("profiles")
    .select("id")
    .eq("username", username)
    .maybeSingle();

  if (existingUser) {
    return { error: "Username đã được sử dụng" };
  }

  // Đăng ký qua Supabase Auth
  const { error } = await supabase.auth.signUp({
    email,
    password,
    options: {
      data: {
        username,
        full_name: username,
        role: "user",
      },
      emailRedirectTo: `${process.env.NEXT_PUBLIC_SITE_URL || "http://localhost:3000"}/auth/callback?type=signup`,
    },
  });

  if (error) {
    if (error.message.includes("already registered")) {
      return { error: "Email đã được đăng ký" };
    }
    return { error: error.message };
  }

  return { success: true, message: "Đăng ký thành công! Kiểm tra email để xác thực tài khoản." };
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
  const email = formData.get("email") as string;

  if (!email) {
    return { error: "Vui lòng nhập email" };
  }

  const { error } = await supabase.auth.resetPasswordForEmail(email, {
    redirectTo: `${typeof window !== "undefined" ? window.location.origin : ""}/auth/callback?type=recovery`,
  });

  if (error) {
    return { error: error.message };
  }

  return { success: true, message: "Đã gửi link đặt lại mật khẩu. Kiểm tra email của bạn." };
}

/**
 * Server Action — Gửi lại email xác thực
 */
export async function resendVerificationAction(formData: FormData) {
  const supabase = await createClient();
  const email = formData.get("email") as string;

  if (!email) {
    return { error: "Vui lòng nhập email" };
  }

  const { error } = await supabase.auth.resend({
    type: "signup",
    email,
  });

  if (error) {
    return { error: error.message };
  }

  return { success: true, message: "Đã gửi lại mã xác thực. Kiểm tra email của bạn." };
}
