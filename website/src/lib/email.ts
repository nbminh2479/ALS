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
 * Gửi email chứa mã OTP xác thực
 */
export async function sendOTP(to: string, otp: string) {
  const subject = "Mã xác thực Ứng tuyển - ALS";
  const html = `
    <div style="font-family: Arial, sans-serif; max-width: 600px; margin: 0 auto;">
      <h2>Mã xác thực của bạn</h2>
      <p>Bạn đã yêu cầu một mã xác thực để tiếp tục quá trình nộp đơn ứng tuyển trên hệ thống ALS.</p>
      <div style="background-color: #f3f4f6; padding: 20px; text-align: center; font-size: 24px; letter-spacing: 5px; font-weight: bold; border-radius: 8px;">
        ${otp}
      </div>
      <p>Mã này có hiệu lực trong vòng 5 phút.</p>
      <p>Nếu bạn không yêu cầu mã này, vui lòng bỏ qua email này.</p>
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
 * Gửi email thông báo kết quả duyệt hồ sơ vai trò
 */
export async function sendRoleApplicationResult(
  to: string,
  approved: boolean,
  reason?: string,
  password?: string,
  autoUsername?: string
) {
  const subject = approved
    ? "✅ Hồ sơ cộng tác viên đã được duyệt - ALS"
    : "❌ Hồ sơ cộng tác viên bị từ chối - ALS";

  const credentialsHtml = password ? `
    <div style="background-color: #f0fdf4; padding: 15px; border-radius: 8px; margin-top: 15px;">
      <p>Tài khoản của bạn đã được tự động khởi tạo. Dưới đây là thông tin đăng nhập:</p>
      <ul style="list-style: none; padding: 0;">
        <li><strong>Tên đăng nhập:</strong> ${autoUsername || to}</li>
        <li><strong>Mật khẩu:</strong> ${password}</li>
      </ul>
      <p>Vui lòng đăng nhập và đổi mật khẩu trong lần đầu tiên sử dụng.</p>
    </div>
  ` : '';

  const html = approved
    ? `
      <div style="font-family: Arial, sans-serif; max-width: 600px; margin: 0 auto;">
        <h2 style="color: #10b981;">Chúc mừng! Hồ sơ của bạn đã được duyệt</h2>
        <p>Hồ sơ đăng ký vai trò cộng tác viên của bạn đã được phê duyệt thành công.</p>
        ${credentialsHtml}
        <p>Bạn có thể đăng nhập ngay bây giờ để sử dụng các tính năng mới.</p>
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

/**
 * Gửi email thông báo Lịch phỏng vấn chống Phishing
 */
export async function sendInterviewEmail(
  to: string,
  candidateName: string,
  role: string,
  timeString: string,
  message?: string
) {
  const subject = `Lịch phỏng vấn trực tuyến - Vai trò ${role === 'content_creator' ? 'Cộng tác viên đăng bài' : 'Cộng tác viên duyệt bài'} (ALS)`;

  const html = `
    <div style="font-family: Arial, sans-serif; max-width: 600px; margin: 0 auto; border: 1px solid #e5e7eb; border-radius: 8px; overflow: hidden;">
      <div style="background-color: #4f46e5; color: white; padding: 20px; text-align: center;">
        <h2 style="margin: 0;">Thông báo Lịch Phỏng vấn</h2>
      </div>
      <div style="padding: 20px;">
        <p>Chào <strong>${candidateName}</strong>,</p>
        <p>Cảm ơn bạn đã ứng tuyển vào hệ thống ALS. Chúng tôi rất vui mừng thông báo bạn đã vượt qua vòng sơ loại và được mời tham gia vòng phỏng vấn trực tuyến.</p>
        
        <div style="background-color: #f3f4f6; padding: 15px; border-radius: 8px; margin: 20px 0;">
          <p style="margin: 0 0 10px 0;"><strong>Vai trò ứng tuyển:</strong> ${role === 'content_creator' ? 'Cộng tác viên đăng bài' : 'Cộng tác viên duyệt bài'}</p>
          <p style="margin: 0;"><strong>Thời gian dự kiến:</strong> <span style="color: #4f46e5; font-weight: bold;">${timeString}</span></p>
        </div>

        ${message ? `<p><strong>Lời nhắn từ Admin:</strong> ${message}</p>` : ''}

        <div style="border-left: 4px solid #f59e0b; background-color: #fffbeb; padding: 15px; margin: 20px 0;">
          <h3 style="color: #d97706; margin-top: 0;">⚠️ CẢNH BÁO BẢO MẬT CHỐNG LỪA ĐẢO</h3>
          <p style="margin-bottom: 0;">Để đảm bảo an toàn tuyệt đối và xác minh đây là email chính chủ từ ALS, chúng tôi <strong>KHÔNG</strong> đính kèm bất kỳ đường link lạ nào trong email này.</p>
          <p>Để lấy đường link tham gia phỏng vấn (Google Meet / Zoom), bạn vui lòng truy cập trực tiếp vào hệ thống của chúng tôi tại trang <strong>Tra cứu hồ sơ</strong>.</p>
        </div>
        
        <p>Hẹn gặp lại bạn trong buổi phỏng vấn!</p>
        <hr style="border: none; border-top: 1px solid #e5e7eb; margin: 20px 0;" />
        <p style="color: #6b7280; font-size: 12px; text-align: center;">ALS - Hệ thống học tập hỗ trợ người khiếm thị</p>
      </div>
    </div>
  `;

  await transporter.sendMail({
    from: '"ALS Recruitment" <' + process.env.EMAIL_USER + '>',
    to,
    subject,
    html,
  });
}

/**
 * Gửi email thông báo xử lý vi phạm bình luận
 */
export async function sendViolationNoticeEmail(
  to: string,
  userName: string,
  commentContent: string,
  reason: string,
  score: number,
  penaltyAction: string
) {
  const subject = `[ALS] Thông báo xử lý vi phạm bình luận`;

  const html = `
    <div style="font-family: Arial, sans-serif; max-width: 600px; margin: 0 auto; border: 1px solid #e5e7eb; border-radius: 8px; overflow: hidden;">
      <div style="background-color: #dc2626; color: white; padding: 20px; text-align: center;">
        <h2 style="margin: 0;">Thông Báo Xử Lý Vi Phạm Bình Luận</h2>
      </div>
      <div style="padding: 20px;">
        <p>Chào <strong>${userName}</strong>,</p>
        <p>Hệ thống kiểm duyệt ALS đã phát hiện bình luận của bạn vi phạm Quy tắc ứng xử của cộng đồng học tập ALS.</p>
        
        <div style="background-color: #fef2f2; border-left: 4px solid #ef4444; padding: 15px; margin: 20px 0; border-radius: 4px;">
          <p style="margin: 0 0 8px 0;"><strong>Bình luận bị xử lý:</strong> "${commentContent}"</p>
          <p style="margin: 0 0 8px 0;"><strong>Thang điểm vi phạm:</strong> <span style="color: #dc2626; font-weight: bold;">${score}/10</span></p>
          <p style="margin: 0 0 8px 0;"><strong>Lý do vi phạm:</strong> ${reason}</p>
          <p style="margin: 0;"><strong>Hình thức xử phạt:</strong> <span style="color: #991b1b; font-weight: bold;">${penaltyAction}</span></p>
        </div>

        <p>ALS là cộng đồng học tập đặc biệt hỗ trợ người khiếm thị. Vui lòng tôn trọng Quy tắc ứng xử để giữ gìn môi trường học tập văn minh, tôn trọng lẫn nhau.</p>
        <hr style="border: none; border-top: 1px solid #e5e7eb; margin: 20px 0;" />
        <p style="color: #6b7280; font-size: 12px; text-align: center;">ALS - Hệ thống học tập hỗ trợ người khiếm thị</p>
      </div>
    </div>
  `;

  try {
    await transporter.sendMail({
      from: `"ALS System" <${process.env.EMAIL_USER}>`,
      to,
      subject,
      html,
    });
    console.log(`[Violation Email] Sent notice to ${to}`);
  } catch (error) {
    console.error(`[Violation Email] Failed to send email to ${to}:`, error);
  }
}

