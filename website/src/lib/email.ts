import nodemailer from "nodemailer";

/**
 * Tạo transporter gửi email qua Gmail SMTP.
 * Sử dụng App Password đã cấu hình trong .env.local
 */
const transporter = nodemailer.createTransport({
  service: "gmail",
  auth: {
    user: process.env.EMAIL_USER,
    pass: process.env.EMAIL_PASS,
  },
});

/**
 * Gửi email thông báo kết quả duyệt hồ sơ vai trò
 */
export async function sendRoleApplicationResult(
  to: string,
  approved: boolean,
  reason?: string
) {
  const subject = approved
    ? "✅ Hồ sơ cộng tác viên đã được duyệt - ALS"
    : "❌ Hồ sơ cộng tác viên bị từ chối - ALS";

  const html = approved
    ? `
      <div style="font-family: Arial, sans-serif; max-width: 600px; margin: 0 auto;">
        <h2 style="color: #10b981;">Chúc mừng! Hồ sơ của bạn đã được duyệt</h2>
        <p>Hồ sơ đăng ký vai trò cộng tác viên của bạn đã được phê duyệt thành công.</p>
        <p>Bạn có thể đăng nhập lại để sử dụng các tính năng mới.</p>
        <hr style="border: none; border-top: 1px solid #e5e7eb; margin: 20px 0;" />
        <p style="color: #6b7280; font-size: 12px;">ALS - Hệ thống học tập hỗ trợ người khiếm thị</p>
      </div>
    `
    : `
      <div style="font-family: Arial, sans-serif; max-width: 600px; margin: 0 auto;">
        <h2 style="color: #ef4444;">Hồ sơ của bạn bị từ chối</h2>
        <p>Rất tiếc, hồ sơ đăng ký vai trò cộng tác viên của bạn không được phê duyệt.</p>
        ${reason ? `<p><strong>Lý do:</strong> ${reason}</p>` : ""}
        <p>Nếu có thắc mắc, vui lòng liên hệ quản trị viên.</p>
        <hr style="border: none; border-top: 1px solid #e5e7eb; margin: 20px 0;" />
        <p style="color: #6b7280; font-size: 12px;">ALS - Hệ thống học tập hỗ trợ người khiếm thị</p>
      </div>
    `;

  await transporter.sendMail({
    from: `"ALS System" <${process.env.EMAIL_USER}>`,
    to,
    subject,
    html,
  });
}

/**
 * Gửi email thông báo bài học được duyệt/từ chối
 */
export async function sendLessonReviewResult(
  to: string,
  lessonTitle: string,
  approved: boolean,
  reason?: string
) {
  const subject = approved
    ? `✅ Bài học "${lessonTitle}" đã được duyệt - ALS`
    : `❌ Bài học "${lessonTitle}" bị từ chối - ALS`;

  const html = approved
    ? `
      <div style="font-family: Arial, sans-serif; max-width: 600px; margin: 0 auto;">
        <h2 style="color: #10b981;">Bài học đã được duyệt!</h2>
        <p>Bài học <strong>"${lessonTitle}"</strong> đã được phê duyệt và hiển thị cho người dùng.</p>
        <hr style="border: none; border-top: 1px solid #e5e7eb; margin: 20px 0;" />
        <p style="color: #6b7280; font-size: 12px;">ALS - Hệ thống học tập hỗ trợ người khiếm thị</p>
      </div>
    `
    : `
      <div style="font-family: Arial, sans-serif; max-width: 600px; margin: 0 auto;">
        <h2 style="color: #ef4444;">Bài học bị từ chối</h2>
        <p>Bài học <strong>"${lessonTitle}"</strong> không được phê duyệt.</p>
        ${reason ? `<p><strong>Lý do:</strong> ${reason}</p>` : ""}
        <p>Bạn có thể chỉnh sửa và gửi lại để xét duyệt, hoặc gửi khiếu nại nếu không đồng ý.</p>
        <hr style="border: none; border-top: 1px solid #e5e7eb; margin: 20px 0;" />
        <p style="color: #6b7280; font-size: 12px;">ALS - Hệ thống học tập hỗ trợ người khiếm thị</p>
      </div>
    `;

  await transporter.sendMail({
    from: `"ALS System" <${process.env.EMAIL_USER}>`,
    to,
    subject,
    html,
  });
}
