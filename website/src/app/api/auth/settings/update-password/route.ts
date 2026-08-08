import { createClient } from "@/lib/supabase/server";
import { NextResponse } from "next/server";

export async function POST(request: Request) {
  try {
    const supabase = await createClient();
    const {
      data: { user },
    } = await supabase.auth.getUser();

    if (!user) {
      return NextResponse.json({ error: "Chưa đăng nhập" }, { status: 401 });
    }

    const body = await request.json();
    const currentPassword = (body.currentPassword as string)?.trim();
    const newPassword = (body.newPassword as string)?.trim();
    const confirmPassword = (body.confirmPassword as string)?.trim();

    if (!currentPassword || !newPassword || !confirmPassword) {
      return NextResponse.json(
        { error: "Vui lòng điền đầy đủ thông tin mật khẩu." },
        { status: 400 }
      );
    }

    if (newPassword.length < 6) {
      return NextResponse.json(
        { error: "Mật khẩu mới phải có ít nhất 6 ký tự." },
        { status: 400 }
      );
    }

    if (newPassword !== confirmPassword) {
      return NextResponse.json(
        { error: "Mật khẩu mới và xác nhận mật khẩu không khớp." },
        { status: 400 }
      );
    }

    if (newPassword === currentPassword) {
      return NextResponse.json(
        { error: "Mật khẩu mới không được trùng với mật khẩu hiện tại." },
        { status: 400 }
      );
    }

    // 1. Xác thực mật khẩu cũ bằng cách thử signIn
    const email = user.email;
    if (email) {
      const { error: signInError } = await supabase.auth.signInWithPassword({
        email,
        password: currentPassword,
      });

      if (signInError) {
        return NextResponse.json(
          { error: "Mật khẩu hiện tại không chính xác." },
          { status: 400 }
        );
      }
    }

    // 2. Cập nhật mật khẩu mới
    const { error: updateError } = await supabase.auth.updateUser({
      password: newPassword,
    });

    if (updateError) {
      console.error("Lỗi đổi mật khẩu:", updateError);
      return NextResponse.json(
        { error: updateError.message || "Không thể cập nhật mật khẩu mới." },
        { status: 500 }
      );
    }

    return NextResponse.json({
      success: true,
      message: "Đổi mật khẩu thành công!",
    });
  } catch (error: any) {
    console.error("Lỗi hệ thống khi đổi mật khẩu:", error);
    return NextResponse.json(
      { error: "Lỗi hệ thống khi đổi mật khẩu." },
      { status: 500 }
    );
  }
}
