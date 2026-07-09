import { createClient } from "@/lib/supabase/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { NextResponse } from "next/server";
import crypto from "crypto";
import { cookies } from "next/headers";
import { verifyGuestSession } from "@/lib/utils/session";

export async function POST(request: Request) {
  try {
    const formData = await request.formData();
    
    const fullName = formData.get("fullName") as string;
    const email = formData.get("email") as string;
    const requestedRole = formData.get("requestedRole") as string;
    const reason = formData.get("reason") as string;
    const otpCode = formData.get("otpCode") as string;
    const cvFile = formData.get("cvFile") as File | null;
    
    // For authenticated users who want to reuse their CV
    const reuseCvUrl = formData.get("reuseCvUrl") as string | null;

    if (!requestedRole || !reason) {
      return NextResponse.json({ error: "Thiếu thông tin bắt buộc" }, { status: 400 });
    }

    const supabase = await createClient();
    const { data: { user } } = await supabase.auth.getUser();

    const adminClient = createAdminClient();
    let cvHash = null;
    let evidenceUrls: string[] = [];
    
    let finalEmail = email;

    // 1. Authenticated or Guest validation
    if (!user) {
      const cookieStore = await cookies();
      const sessionCookie = cookieStore.get("guest_session")?.value;
      const sessionEmail = verifyGuestSession(sessionCookie);

      if (sessionEmail) {
        // Guest with valid session
        finalEmail = sessionEmail;
        if (!fullName) {
          return NextResponse.json({ error: "Vui lòng nhập họ và tên" }, { status: 400 });
        }
      } else {
        // Guest without session, needs OTP
        if (!fullName || !email || !otpCode) {
          return NextResponse.json({ error: "Vui lòng điền đủ thông tin và mã xác nhận" }, { status: 400 });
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
      // For authenticated user, get their email and name if not provided
      const { data: profile } = await supabase.from("profiles").select("full_name").eq("id", user.id).single();
      if (!fullName && profile) {
        // use profile data
      }
      finalEmail = user.email || email;
    }

    // 2. Handle CV Upload and deduplication
    if (cvFile && cvFile.size > 0) {
      // Calculate hash for deduplication
      const arrayBuffer = await cvFile.arrayBuffer();
      const buffer = Buffer.from(arrayBuffer);
      cvHash = crypto.createHash('sha256').update(buffer).digest('hex');

      // Check if hash exists
      const { data: existingApp } = await adminClient
        .from("role_applications")
        .select("id")
        .eq("cv_hash", cvHash)
        .limit(1)
        .single();

      if (existingApp) {
        return NextResponse.json({ error: "CV này đã được nộp trước đó. Vui lòng sử dụng file khác hoặc rút đơn cũ." }, { status: 400 });
      }

      // Upload file
      const fileName = `${Date.now()}_${cvFile.name}`;
      const folder = user ? user.id : 'guests';
      const filePath = `${folder}/${fileName}`;

      const { error: uploadError } = await adminClient.storage
        .from("role-applications")
        .upload(filePath, buffer, { contentType: cvFile.type });

      if (uploadError) {
        return NextResponse.json({ error: "Lỗi khi upload CV" }, { status: 500 });
      }

      const { data: publicUrlData } = adminClient.storage
        .from("role-applications")
        .getPublicUrl(filePath);
        
      evidenceUrls = [publicUrlData.publicUrl];
    } else if (reuseCvUrl) {
      evidenceUrls = [reuseCvUrl];
    } else {
      return NextResponse.json({ error: "Vui lòng tải lên CV" }, { status: 400 });
    }

    // 3. Save or Update application
    const searchEmail = finalEmail;
    
    // Find if user already has a pending application
    let existingPendingQuery = adminClient.from("role_applications").select("id").eq("status", "pending");
    if (user) {
      existingPendingQuery = existingPendingQuery.eq("user_id", user.id);
    } else if (searchEmail) {
      existingPendingQuery = existingPendingQuery.eq("email", searchEmail);
    }
    
    const { data: existingPendingApp } = await existingPendingQuery.maybeSingle();

    const applicationData = {
      user_id: user ? user.id : null,
      email: searchEmail,
      full_name: fullName,
      requested_role: requestedRole,
      reason,
      evidence_urls: evidenceUrls,
      cv_hash: cvHash,
      status: 'pending'
    };

    if (existingPendingApp) {
      // Cập nhật đơn cũ đang chờ duyệt (Ghi đè)
      const { error: updateError } = await adminClient
        .from("role_applications")
        .update(applicationData)
        .eq("id", existingPendingApp.id);

      if (updateError) {
        console.error("Lỗi cập nhật đơn:", updateError);
        return NextResponse.json({ error: "Lỗi hệ thống khi cập nhật đơn ứng tuyển" }, { status: 500 });
      }

      return NextResponse.json({ success: true, message: "Đã cập nhật hồ sơ cũ thành công" });
    } else {
      // Lưu đơn mới
      const { error: insertError } = await adminClient
        .from("role_applications")
        .insert(applicationData);

      if (insertError) {
        console.error("Lỗi lưu đơn:", insertError);
        return NextResponse.json({ error: "Lỗi hệ thống khi lưu đơn ứng tuyển" }, { status: 500 });
      }

      return NextResponse.json({ success: true, message: "Nộp đơn ứng tuyển thành công" });
    }
  } catch (error: any) {
    console.error("Lỗi submit application:", error);
    return NextResponse.json({ error: "Đã xảy ra lỗi hệ thống" }, { status: 500 });
  }
}
