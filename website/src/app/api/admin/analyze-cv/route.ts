import { createClient } from "@/lib/supabase/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { NextResponse } from "next/server";
import { analyzeCV } from "@/lib/gemini";

export async function POST(request: Request) {
  try {
    // 1. Verify admin
    const supabase = await createClient();
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) {
      return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    }

    const { data: profile } = await supabase
      .from("profiles")
      .select("role")
      .eq("id", user.id)
      .single();

    if (!profile || profile.role !== "admin") {
      return NextResponse.json({ error: "Chỉ admin mới có quyền thực hiện" }, { status: 403 });
    }

    // 2. Get application ID
    const { appId } = await request.json();
    if (!appId) {
      return NextResponse.json({ error: "Thiếu appId" }, { status: 400 });
    }

    // 3. Fetch the application
    const adminClient = createAdminClient();
    const { data: app, error: appError } = await adminClient
      .from("role_applications")
      .select("*")
      .eq("id", appId)
      .single();

    if (appError || !app) {
      return NextResponse.json({ error: "Không tìm thấy hồ sơ" }, { status: 404 });
    }

    if (!app.evidence_urls || app.evidence_urls.length === 0) {
      return NextResponse.json({ error: "Hồ sơ không có file CV đính kèm" }, { status: 400 });
    }

    // 4. Download the first CV file from Supabase Storage
    const fileUrl = app.evidence_urls[0];
    let relativePath = fileUrl;
    if (fileUrl.startsWith("http")) {
      const parts = fileUrl.split("/role-applications/");
      if (parts.length > 1) {
        relativePath = decodeURIComponent(parts[1]);
      }
    }

    const { data: fileData, error: downloadError } = await adminClient.storage
      .from("role-applications")
      .download(relativePath);

    if (downloadError || !fileData) {
      console.error("[AnalyzeCV] Download error:", downloadError);
      return NextResponse.json({ error: "Không thể tải file CV từ storage" }, { status: 500 });
    }

    // 5. Determine mime type from file path
    let mimeType = "application/octet-stream";
    const lowerPath = relativePath.toLowerCase();
    if (lowerPath.endsWith(".pdf")) mimeType = "application/pdf";
    else if (lowerPath.endsWith(".jpg") || lowerPath.endsWith(".jpeg")) mimeType = "image/jpeg";
    else if (lowerPath.endsWith(".png")) mimeType = "image/png";
    else if (lowerPath.endsWith(".webp")) mimeType = "image/webp";

    // 6. Convert Blob to Buffer and call Gemini
    const arrayBuffer = await fileData.arrayBuffer();
    const buffer = Buffer.from(arrayBuffer);

    if (!process.env.GEMINI_API_KEY) {
      return NextResponse.json({ error: "GEMINI_API_KEY chưa được cấu hình" }, { status: 500 });
    }

    const aiResult = await analyzeCV(buffer, mimeType, app.requested_role, app.reason || "");

    if (!aiResult) {
      return NextResponse.json({ error: "AI không thể phân tích file này" }, { status: 500 });
    }

    // Format the result into a readable markdown summary
    const formattedSummary = `**Thông tin trích xuất:**\n${aiResult.cv_info}\n\n**Đánh giá:**\n${aiResult.evaluation}`;

    // 7. Update the application record with AI results
    const { error: updateError } = await adminClient
      .from("role_applications")
      .update({
        ai_score: aiResult.score,
        ai_summary: formattedSummary,
      })
      .eq("id", appId);

    if (updateError) {
      console.error("[AnalyzeCV] Update error:", updateError);
      return NextResponse.json({ error: "Lưu kết quả AI thất bại" }, { status: 500 });
    }

    return NextResponse.json({
      success: true,
      ai_score: aiResult.score,
      ai_summary: formattedSummary,
    });

  } catch (error: any) {
    console.error("[AnalyzeCV] Error:", error);
    return NextResponse.json({ error: "Lỗi hệ thống: " + error.message }, { status: 500 });
  }
}
