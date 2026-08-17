import { createClient } from "@/lib/supabase/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { NextResponse } from "next/server";
import { cookies } from "next/headers";
import { verifyGuestSession } from "@/lib/utils/session";

export async function POST(request: Request) {
  try {
    const formData = await request.formData();
    
    const fullName = (formData.get("fullName") as string)?.trim() || "";
    const email = (formData.get("email") as string)?.trim() || "";
    const requestedRole = formData.get("requestedRole") as string;
    const reason = formData.get("reason") as string;
    const otpCode = (formData.get("otpCode") as string)?.trim() || "";
    const cvFiles = formData.getAll("cvFile").filter(f => f instanceof File && f.size > 0) as File[];
    const reuseCvUrl = formData.get("reuseCvUrl") as string | null;

    if (!requestedRole || !reason) {
      return NextResponse.json({ error: "Thiếu thông tin bắt buộc" }, { status: 400 });
    }

    const supabase = await createClient();
    const { data: { user } } = await supabase.auth.getUser();

    const adminClient = createAdminClient();
    let evidenceUrls: string[] = [];
    let finalEmail = email;
    let finalFullName = fullName;

    // 1. Authenticated or Guest validation
    if (!user) {
      const cookieStore = await cookies();
      const sessionCookie = cookieStore.get("guest_session")?.value;
      const sessionEmail = verifyGuestSession(sessionCookie);

      if (sessionEmail) {
        // Guest with valid session
        finalEmail = sessionEmail;
        if (!finalFullName) {
          return NextResponse.json({ error: "Vui lòng nhập họ và tên" }, { status: 400 });
        }
      } else {
        // Guest without session, needs OTP
        if (!finalFullName || !email || !otpCode) {
          return NextResponse.json({ error: "Vui lòng điền đủ họ tên, email và mã xác nhận" }, { status: 400 });
        }

        // Verify OTP
        const { data: otpData, error: otpError } = await adminClient
          .from("email_otps")
          .select("*")
          .eq("email", email)
          .eq("otp_code", otpCode)
          .gte("expires_at", new Date().toISOString())
          .order("created_at", { ascending: false })
          .limit(1)
          .single();

        if (otpError || !otpData) {
          return NextResponse.json({ error: "Mã xác thực không hợp lệ hoặc đã hết hạn" }, { status: 400 });
        }
      }
    } else {
      // For authenticated user, get profile defaults if needed
      const { data: profile } = await supabase
        .from("profiles")
        .select("full_name, contact_email")
        .eq("id", user.id)
        .single();

      if (!finalFullName) {
        finalFullName = profile?.full_name || "Ứng viên";
      }

      const userRealEmail = profile?.contact_email || (user.email && !user.email.endsWith("@als.internal") ? user.email : null);
      finalEmail = email || userRealEmail || "";
    }

    // 2. Handle CV Upload and Reused CVs
    const reuseCvUrls = formData.getAll("reuseCvUrls").filter(u => typeof u === "string" && u.trim().length > 0) as string[];
    const singleReuse = (formData.get("reuseCvUrl") as string)?.trim() || null;

    if (cvFiles && cvFiles.length > 0) {
      for (const file of cvFiles) {
        const arrayBuffer = await file.arrayBuffer();
        const buffer = Buffer.from(arrayBuffer);
        
        let mimeType = file.type;
        if (file.name.toLowerCase().endsWith(".pdf")) {
          mimeType = "application/pdf";
        }

        // Sanitize file name: remove Vietnamese diacritics, spaces, and special chars
        const fileExt = file.name.split('.').pop()?.toLowerCase() || 'bin';
        const baseName = file.name
          .replace(/\.[^/.]+$/, '') // remove extension
          .normalize('NFD').replace(/[\u0300-\u036f]/g, '') // remove diacritics
          .replace(/đ/g, 'd').replace(/Đ/g, 'D') // handle đ separately
          .replace(/[^a-zA-Z0-9_-]/g, '_') // replace non-ASCII with underscore
          .replace(/_+/g, '_') // collapse multiple underscores
          .substring(0, 80); // limit length

        const fileName = `${Date.now()}_${baseName}.${fileExt}`;
        const folder = user ? user.id : 'guests';
        const filePath = `${folder}/${fileName}`;

        const { error: uploadError } = await adminClient.storage
          .from("role-applications")
          .upload(filePath, buffer, { contentType: mimeType || "application/octet-stream" });

        if (uploadError) {
          console.error("[Submit] Upload error details:", JSON.stringify(uploadError), "filePath:", filePath);
          return NextResponse.json({ error: `Lỗi khi upload hồ sơ: ${uploadError.message}` }, { status: 500 });
        }

        const { data: publicUrlData } = adminClient.storage
          .from("role-applications")
          .getPublicUrl(filePath);

        evidenceUrls.push(publicUrlData.publicUrl);
      }

      // Nếu người dùng vừa tải file mới vừa muốn giữ các file cũ
      if (reuseCvUrls && reuseCvUrls.length > 0) {
        evidenceUrls.push(...reuseCvUrls);
      }
    } else if (reuseCvUrls && reuseCvUrls.length > 0) {
      evidenceUrls = reuseCvUrls;
    } else if (singleReuse) {
      evidenceUrls = [singleReuse];
    } else {
      return NextResponse.json({ error: "Vui lòng tải lên file CV hoặc chọn giữ lại tài liệu hồ sơ" }, { status: 400 });
    }

    // 3. Save or Update application
    // - Nếu có appId: Người dùng CHỦ ĐỘNG chọn cập nhật hồ sơ cụ thể đang chờ duyệt
    // - Nếu KHÔNG có appId (Mặc định): Luôn tạo mới (INSERT) một bộ hồ sơ độc lập, không ghi đè hồ sơ cũ
    const appIdToUpdate = (formData.get("appId") as string)?.trim() || null;

    const applicationData = {
      user_id: user ? user.id : null,
      email: finalEmail,
      full_name: finalFullName,
      requested_role: requestedRole,
      reason,
      evidence_urls: evidenceUrls,
      cv_hash: null,
      status: 'pending',
      ai_score: null,
      ai_summary: null,
    };

    if (appIdToUpdate) {
      const { error: updateError } = await adminClient
        .from("role_applications")
        .update(applicationData)
        .eq("id", appIdToUpdate)
        .eq("status", "pending");

      if (updateError) {
        console.error("Lỗi cập nhật đơn:", updateError);
        return NextResponse.json({ error: `Lỗi hệ thống khi cập nhật đơn ứng tuyển: ${updateError.message}` }, { status: 500 });
      }

      return NextResponse.json({ success: true, message: "Đã cập nhật hồ sơ thành công!" });
    } else {
      // 3.2. Chống spam: Kiểm tra xem Email/Tài khoản này đã có đơn 'pending' nào cho CÙNG VAI TRÒ này chưa
      let checkQuery = adminClient
        .from("role_applications")
        .select("id, application_code, requested_role")
        .eq("status", "pending")
        .eq("requested_role", requestedRole);

      if (user) {
        checkQuery = checkQuery.or(`user_id.eq.${user.id},email.eq.${finalEmail}`);
      } else {
        checkQuery = checkQuery.eq("email", finalEmail);
      }

      const { data: existingPending } = await checkQuery.limit(1).maybeSingle();

      if (existingPending) {
        const roleName = requestedRole === "content_creator" ? "Cộng tác viên đăng bài (Creator)" : "Cộng tác viên duyệt bài (Reviewer)";
        const codeDisplay = existingPending.application_code ? `#${existingPending.application_code}` : "";
        return NextResponse.json({
          error: `Email ${finalEmail} hiện đã có hồ sơ ${codeDisplay} cho vai trò "${roleName}" đang chờ xét duyệt. Bạn vui lòng sử dụng nút "✏️ Chỉnh sửa / Bổ sung file" ở danh sách hồ sơ bên trái để cập nhật hoặc đợi Admin phản hồi trước khi nộp đơn mới.`
        }, { status: 400 });
      }

      // Lưu đơn mới
      const { error: insertError } = await adminClient
        .from("role_applications")
        .insert(applicationData);

      if (insertError) {
        console.error("Lỗi lưu đơn mới:", insertError);
        return NextResponse.json({ error: `Lỗi hệ thống khi lưu đơn ứng tuyển: ${insertError.message}` }, { status: 500 });
      }

      return NextResponse.json({ success: true, message: "Nộp hồ sơ ứng tuyển mới thành công!" });
    }
  } catch (error: any) {
    console.error("Lỗi submit application:", error);
    return NextResponse.json({ error: "Đã xảy ra lỗi hệ thống" }, { status: 500 });
  }
}
