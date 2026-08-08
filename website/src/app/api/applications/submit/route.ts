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
    const cvFiles = formData.getAll("cvFile").filter(f => f instanceof File && f.size > 0) as File[];
    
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
      // For authenticated user, get their profile data
      const { data: profile } = await supabase.from("profiles").select("full_name, contact_email").eq("id", user.id).single();
      if (!fullName && profile?.full_name) {
        // use profile data if not provided
      }
      const userRealEmail = profile?.contact_email || (user.email && !user.email.endsWith("@als.internal") ? user.email : null);
      finalEmail = email || userRealEmail || "";
    }

    // 2. Handle CV Upload and deduplication
    if (cvFiles && cvFiles.length > 0) {
      for (const file of cvFiles) {
        const arrayBuffer = await file.arrayBuffer();
        const buffer = Buffer.from(arrayBuffer);
        
        let mimeType = file.type;
        if (file.name.toLowerCase().endsWith(".pdf")) {
          mimeType = "application/pdf";
        }
        


        // Optional: Hash calculation per file can be done here if needed
        // but for now we just upload them all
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
          console.error("[Submit] Upload error details:", JSON.stringify(uploadError), "filePath:", filePath, "mimeType:", mimeType, "bufferSize:", buffer.length);
          return NextResponse.json({ error: `Lỗi khi upload hồ sơ: ${uploadError.message}` }, { status: 500 });
        }

        const { data: publicUrlData } = adminClient.storage
          .from("role-applications")
          .getPublicUrl(filePath);

        evidenceUrls.push(publicUrlData.publicUrl);
      }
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
      status: 'pending',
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
