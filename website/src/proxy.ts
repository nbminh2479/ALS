import { createServerClient } from "@supabase/ssr";
import { NextResponse } from "next/server";
import type { NextRequest } from "next/server";

/**
 * Middleware xác thực và phân quyền.
 * - Kiểm tra session Supabase
 * - Redirect chưa đăng nhập → /login
 * - Chặn truy cập trái phép theo role
 */
export async function proxy(request: NextRequest) {
  let supabaseResponse = NextResponse.next({ request });

  const supabase = createServerClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!,
    {
      cookies: {
        getAll() {
          return request.cookies.getAll();
        },
        setAll(cookiesToSet) {
          cookiesToSet.forEach(({ name, value, options }) =>
            request.cookies.set(name, value)
          );
          supabaseResponse = NextResponse.next({ request });
          cookiesToSet.forEach(({ name, value, options }) =>
            supabaseResponse.cookies.set(name, value, options)
          );
        },
      },
    }
  );

  // Lấy user hiện tại từ session
  const {
    data: { user },
  } = await supabase.auth.getUser();

  const pathname = request.nextUrl.pathname;

  // === Cửa sổ Đặt lại mật khẩu mới: Luôn cho phép truy cập mà không bị redirect sang trang chủ ===
  if (pathname === "/reset-password") {
    return supabaseResponse;
  }

  // === Các route KHÔNG cần auth ===
  const publicRoutes = [
    "/login",
    "/forgot-password",
    "/reset-password",
    "/auth/callback",
    "/lookup",
    "/apply-role",
    "/api/auth/send-otp",
    "/api/applications/lookup",
    "/api/applications/submit",
    "/api/applications/cancel"
  ];
  const isPublicRoute = publicRoutes.some((route) => pathname.startsWith(route));

  // Nếu chưa đăng nhập và truy cập route cần auth → redirect login
  if (!user && !isPublicRoute && pathname !== "/") {
    const url = request.nextUrl.clone();
    url.pathname = "/login";
    return NextResponse.redirect(url);
  }

  // Nếu đã đăng nhập và truy cập trang auth (trừ reset-password) → redirect dashboard
  if (user && isPublicRoute && pathname !== "/reset-password") {
    const url = request.nextUrl.clone();
    url.pathname = "/overview";
    return NextResponse.redirect(url);
  }

  // === Phân quyền theo role (chỉ khi đã đăng nhập và truy cập dashboard) ===
  if (user && !isPublicRoute && pathname !== "/") {
    // Lấy profile + role + banned_until
    const { data: profile } = await supabase
      .from("profiles")
      .select("role, is_active, banned_until")
      .eq("id", user.id)
      .single();

    const isTempBanned = profile?.banned_until && new Date(profile.banned_until) > new Date();

    // Tài khoản bị vô hiệu hóa hoặc tạm khóa
    if (profile && (!profile.is_active || isTempBanned)) {
      await supabase.auth.signOut();
      const url = request.nextUrl.clone();
      url.pathname = "/login";
      url.searchParams.set("error", isTempBanned ? "account_suspended" : "account_disabled");
      return NextResponse.redirect(url);
    }


    const role = profile?.role || "user";
    const allowedRoles = ["admin", "content_creator", "content_reviewer"];

    // Chặn hoàn toàn tài khoản người học thông thường ('user') chưa được duyệt đơn
    if (!allowedRoles.includes(role)) {
      await supabase.auth.signOut();
      const url = request.nextUrl.clone();
      url.pathname = "/login";
      url.searchParams.set("error", "unauthorized_role");
      return NextResponse.redirect(url);
    }

    // Kiểm tra quyền truy cập theo route
    const adminOnlyRoutes = ["/users", "/analytics", "/topics"];
    const creatorRoutes = ["/creator"];
    const reviewerRoutes = ["/reviews", "/complaints"];

    // Admin có quyền truy cập tất cả
    if (role === "admin") {
      return supabaseResponse;
    }

    // Chặn user/creator/reviewer truy cập trang admin
    if (adminOnlyRoutes.some((r) => pathname.startsWith(r))) {
      const url = request.nextUrl.clone();
      url.pathname = "/overview";
      return NextResponse.redirect(url);
    }

    // Chặn user/reviewer truy cập trang creator
    if (creatorRoutes.some((r) => pathname.startsWith(r)) && role !== "content_creator") {
      const url = request.nextUrl.clone();
      url.pathname = "/overview";
      return NextResponse.redirect(url);
    }

    // Chặn user/creator truy cập trang reviewer (reviewer route chỉ cho reviewer và admin)
    if (reviewerRoutes.some((r) => pathname.startsWith(r)) && role !== "content_reviewer") {
      const url = request.nextUrl.clone();
      url.pathname = "/overview";
      return NextResponse.redirect(url);
    }

    // Chặn user đã được gán role khác truy cập trang apply-role
    if (pathname.startsWith("/apply-role") && role !== "user") {
      const url = request.nextUrl.clone();
      url.pathname = "/overview";
      return NextResponse.redirect(url);
    }
  }

  return supabaseResponse;
}

export const config = {
  matcher: [
    /*
     * Match tất cả request trừ:
     * - _next/static (static files)
     * - _next/image (image optimization)
     * - favicon.ico, sitemap.xml, robots.txt
     * - Các file public (svg, png, jpg, etc.)
     */
    "/((?!_next/static|_next/image|favicon.ico|sitemap.xml|robots.txt|.*\\.(?:svg|png|jpg|jpeg|gif|webp)$).*)",
  ],
};
