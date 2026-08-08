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
export async function sendOTP(
  to: string, 
  otp: string, 
  purpose: "link_email" | "change_email" | "change_username" | "apply" | string = "apply"
) {
  let subject = "Mã xác thực Ứng tuyển - Audify";
  let title = "Mã xác thực của bạn";
  let description = "Bạn đã yêu cầu một mã xác thực để tiếp tục quá trình nộp đơn ứng tuyển trên hệ thống Audify.";

  if (purpose === "link_email") {
    subject = "Mã xác thực liên kết Email tài khoản - Audify";
    title = "Xác thực liên kết Email mới";
    description = "Bạn đang thực hiện liên kết địa chỉ email này với tài khoản trên hệ thống Audify. Vui lòng nhập mã OTP bên dưới để xác nhận địa chỉ email của bạn.";
  } else if (purpose === "change_email") {
    subject = "Mã xác thực thay đổi Email tài khoản - Audify";
    title = "Xác thực thay đổi Email liên hệ";
    description = "Hệ thống nhận được yêu cầu đổi email liên hệ cho tài khoản của bạn trên Audify. Vui lòng sử dụng mã OTP dưới đây để xác thực.";
  } else if (purpose === "change_username") {
    subject = "Mã xác thực thay đổi Tên đăng nhập - Audify";
    title = "Xác thực thay đổi Username";
    description = "Hệ thống nhận được yêu cầu đổi Tên đăng nhập (Username) cho tài khoản của bạn trên Audify. Vui lòng sử dụng mã OTP dưới đây để xác thực.";
  }

  const html = `
    <div style="font-family: Arial, sans-serif; max-width: 600px; margin: 0 auto; border: 1px solid #e5e7eb; border-radius: 8px; overflow: hidden;">
      <div style="background-color: #4f46e5; color: white; padding: 20px; text-align: center;">
        <h2 style="margin: 0; font-size: 20px;">${title}</h2>
      </div>
      <div style="padding: 24px;">
        <p style="color: #374151; font-size: 15px; line-height: 1.5; margin-top: 0;">${description}</p>
        <div style="background-color: #f3f4f6; padding: 18px; text-align: center; font-size: 28px; letter-spacing: 6px; font-weight: bold; color: #1e1b4b; border-radius: 8px; margin: 20px 0; border: 1px dashed #cbd5e1;">
          ${otp}
        </div>
        <p style="color: #4b5563; font-size: 13px; margin-bottom: 5px;">⏱️ Mã này có hiệu lực trong vòng <strong>5 phút</strong>.</p>
        <p style="color: #ef4444; font-size: 13px; margin-top: 0;">⚠️ Nếu bạn không yêu cầu mã này, vui lòng bỏ qua email để đảm bảo an toàn cho tài khoản.</p>
        <hr style="border: none; border-top: 1px solid #e5e7eb; margin: 20px 0;" />
        <p style="color: #6b7280; font-size: 12px; text-align: center; margin: 0;">Audify - Hệ thống học tập hỗ trợ người khiếm thị</p>
      </div>
    </div>
  `;

  await transporter.sendMail({
    from: `"Audify Security" <${process.env.EMAIL_USER}>`,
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
    ? "✅ Hồ sơ cộng tác viên đã được duyệt - Audify"
    : "❌ Hồ sơ cộng tác viên bị từ chối - Audify";

  const credentialsHtml = password ? `
    <div style="background-color: #f0fdf4; border: 1px solid #bbf7d0; padding: 18px; border-radius: 8px; margin: 20px 0;">
      <h3 style="color: #166534; margin-top: 0; margin-bottom: 10px;">🔑 Thông tin đăng nhập tài khoản</h3>
      <p style="margin: 0 0 10px 0; color: #374151;">Tài khoản quản lý của bạn đã được khởi tạo thành công trên hệ thống:</p>
      <div style="background-color: #ffffff; padding: 12px 16px; border-radius: 6px; border: 1px dashed #86efac; margin-bottom: 12px;">
        <p style="margin: 4px 0;"><strong>Tên đăng nhập:</strong> <span style="font-family: monospace; font-size: 15px; color: #1e40af;">${autoUsername || to}</span></p>
        <p style="margin: 4px 0;"><strong>Mật khẩu ban đầu:</strong> <span style="font-family: monospace; font-size: 15px; color: #dc2626;">${password}</span></p>
      </div>
      <p style="margin: 0; font-size: 13px; color: #4b5563;">
        💡 <strong>Hướng dẫn:</strong> Vui lòng dùng <strong>Tên đăng nhập</strong> và <strong>Mật khẩu</strong> trên để đăng nhập. Sau khi đăng nhập thành công, bạn hãy vào mục <strong>Cài đặt</strong> để liên kết Email cá nhân chính thức và đổi mật khẩu mới theo mong muốn.
      </p>
    </div>
  ` : '';

  const html = approved
    ? `
      <div style="font-family: Arial, sans-serif; max-width: 600px; margin: 0 auto; border: 1px solid #e5e7eb; border-radius: 8px; overflow: hidden;">
        <div style="background-color: #10b981; color: white; padding: 20px; text-align: center;">
          <h2 style="margin: 0;">Chúc mừng! Hồ sơ của bạn đã được duyệt</h2>
        </div>
        <div style="padding: 20px;">
          <p>Xin chào,</p>
          <p>Hồ sơ đăng ký vai trò cộng tác viên của bạn đã được quản trị viên Audify phê duyệt thành công.</p>
          ${credentialsHtml}
          <p>Bạn có thể truy cập hệ thống ngay bây giờ để bắt đầu đăng tải hoặc kiểm duyệt nội dung.</p>
          <hr style="border: none; border-top: 1px solid #e5e7eb; margin: 20px 0;" />
          <p style="color: #6b7280; font-size: 12px; text-align: center;">Audify - Hệ thống học tập hỗ trợ người khiếm thị</p>
        </div>
      </div>
    `
    : `
      <div style="font-family: Arial, sans-serif; max-width: 600px; margin: 0 auto; border: 1px solid #e5e7eb; border-radius: 8px; overflow: hidden;">
        <div style="background-color: #ef4444; color: white; padding: 20px; text-align: center;">
          <h2 style="margin: 0;">Thông Báo Kết Quả Xét Duyệt Hồ Sơ</h2>
        </div>
        <div style="padding: 20px;">
          <p>Xin chào,</p>
          <p>Rất tiếc, hồ sơ đăng ký vai trò cộng tác viên của bạn chưa được phê duyệt trong đợt này.</p>
          ${reason ? `<div style="background-color: #fef2f2; border-left: 4px solid #ef4444; padding: 12px; margin: 15px 0;"><p style="margin: 0;"><strong>Lý do từ chối:</strong> ${reason}</p></div>` : ""}
          <p>Nếu có thắc mắc hoặc cần hỗ trợ thêm thông tin, bạn vui lòng liên hệ quản trị viên.</p>
          <hr style="border: none; border-top: 1px solid #e5e7eb; margin: 20px 0;" />
          <p style="color: #6b7280; font-size: 12px; text-align: center;">Audify - Hệ thống học tập hỗ trợ người khiếm thị</p>
        </div>
      </div>
    `;

  await transporter.sendMail({
    from: `"Audify System" <${process.env.EMAIL_USER}>`,
    to,
    subject,
    html,
  });
}

/**
 * Gửi email đặt lại mật khẩu
 */
export async function sendResetPasswordEmail(to: string, resetLink: string) {
  const subject = "Khôi phục mật khẩu tài khoản - Audify";
  const html = `
    <div style="font-family: Arial, sans-serif; max-width: 600px; margin: 0 auto; border: 1px solid #e5e7eb; border-radius: 8px; overflow: hidden;">
      <div style="background-color: #4f46e5; color: white; padding: 20px; text-align: center;">
        <h2 style="margin: 0;">Yêu Cầu Đặt Lại Mật Khẩu</h2>
      </div>
      <div style="padding: 20px;">
        <p>Xin chào,</p>
        <p>Hệ thống nhận được yêu cầu đặt lại mật khẩu cho tài khoản liên kết với địa chỉ email này trên Audify.</p>
        <div style="text-align: center; margin: 25px 0;">
          <a href="${resetLink}" style="background-color: #4f46e5; color: white; padding: 12px 24px; text-decoration: none; border-radius: 6px; font-weight: bold; display: inline-block;">
            Đặt lại mật khẩu
          </a>
        </div>
        <p style="color: #4b5563; font-size: 13px;">Nếu nút bấm trên không hoạt động, bạn có thể sao chép liên kết sau dán vào trình duyệt:</p>
        <p style="background-color: #f3f4f6; padding: 10px; border-radius: 4px; font-size: 12px; word-break: break-all; color: #4b5563;">${resetLink}</p>
        <p style="color: #6b7280; font-size: 12px;">Liên kết này có hiệu lực trong 1 giờ. Nếu bạn không yêu cầu đặt lại mật khẩu, vui lòng bỏ qua email này.</p>
        <hr style="border: none; border-top: 1px solid #e5e7eb; margin: 20px 0;" />
        <p style="color: #6b7280; font-size: 12px; text-align: center;">Audify - Hệ thống học tập hỗ trợ người khiếm thị</p>
      </div>
    </div>
  `;

  await transporter.sendMail({
    from: `"Audify Security" <${process.env.EMAIL_USER}>`,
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
    ? `✅ Bài học "${lessonTitle}" đã được duyệt - Audify`
    : `❌ Bài học "${lessonTitle}" bị từ chối - Audify`;

  const html = approved
    ? `
      <div style="font-family: Arial, sans-serif; max-width: 600px; margin: 0 auto;">
        <h2 style="color: #10b981;">Bài học đã được duyệt!</h2>
        <p>Bài học <strong>"${lessonTitle}"</strong> đã được phê duyệt và hiển thị cho người dùng.</p>
        <hr style="border: none; border-top: 1px solid #e5e7eb; margin: 20px 0;" />
        <p style="color: #6b7280; font-size: 12px;">Audify - Hệ thống học tập hỗ trợ người khiếm thị</p>
      </div>
    `
    : `
      <div style="font-family: Arial, sans-serif; max-width: 600px; margin: 0 auto;">
        <h2 style="color: #ef4444;">Bài học bị từ chối</h2>
        <p>Bài học <strong>"${lessonTitle}"</strong> không được phê duyệt.</p>
        ${reason ? `<p><strong>Lý do:</strong> ${reason}</p>` : ""}
        <p>Bạn có thể chỉnh sửa và gửi lại để xét duyệt, hoặc gửi khiếu nại nếu không đồng ý.</p>
        <hr style="border: none; border-top: 1px solid #e5e7eb; margin: 20px 0;" />
        <p style="color: #6b7280; font-size: 12px;">Audify - Hệ thống học tập hỗ trợ người khiếm thị</p>
      </div>
    `;

  await transporter.sendMail({
    from: `"Audify System" <${process.env.EMAIL_USER}>`,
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
  const subject = `Lịch phỏng vấn trực tuyến - Vai trò ${role === 'content_creator' ? 'Cộng tác viên đăng bài' : 'Cộng tác viên duyệt bài'} (Audify)`;

  const html = `
    <div style="font-family: Arial, sans-serif; max-width: 600px; margin: 0 auto; border: 1px solid #e5e7eb; border-radius: 8px; overflow: hidden;">
      <div style="background-color: #4f46e5; color: white; padding: 20px; text-align: center;">
        <h2 style="margin: 0;">Thông báo Lịch Phỏng vấn</h2>
      </div>
      <div style="padding: 20px;">
        <p>Chào <strong>${candidateName}</strong>,</p>
        <p>Cảm ơn bạn đã ứng tuyển vào hệ thống Audify. Chúng tôi rất vui mừng thông báo bạn đã vượt qua vòng sơ loại và được mời tham gia vòng phỏng vấn trực tuyến.</p>
        
        <div style="background-color: #f3f4f6; padding: 15px; border-radius: 8px; margin: 20px 0;">
          <p style="margin: 0 0 10px 0;"><strong>Vai trò ứng tuyển:</strong> ${role === 'content_creator' ? 'Cộng tác viên đăng bài' : 'Cộng tác viên duyệt bài'}</p>
          <p style="margin: 0;"><strong>Thời gian dự kiến:</strong> <span style="color: #4f46e5; font-weight: bold;">${timeString}</span></p>
        </div>

        ${message ? `<p><strong>Lời nhắn từ Admin:</strong> ${message}</p>` : ''}

        <div style="border-left: 4px solid #f59e0b; background-color: #fffbeb; padding: 15px; margin: 20px 0;">
          <h3 style="color: #d97706; margin-top: 0;">⚠️ CẢNH BÁO BẢO MẬT CHỐNG LỪA ĐẢO</h3>
          <p style="margin-bottom: 0;">Để đảm bảo an toàn tuyệt đối và xác minh đây là email chính chủ từ Audify, chúng tôi <strong>KHÔNG</strong> đính kèm bất kỳ đường link lạ nào trong email này.</p>
          <p>Để lấy đường link tham gia phỏng vấn (Google Meet / Zoom), bạn vui lòng truy cập trực tiếp vào hệ thống của chúng tôi tại trang <strong>Tra cứu hồ sơ</strong>.</p>
        </div>
        
        <p>Hẹn gặp lại bạn trong buổi phỏng vấn!</p>
        <hr style="border: none; border-top: 1px solid #e5e7eb; margin: 20px 0;" />
        <p style="color: #6b7280; font-size: 12px; text-align: center;">Audify - Hệ thống học tập hỗ trợ người khiếm thị</p>
      </div>
    </div>
  `;

  await transporter.sendMail({
    from: '"Audify Recruitment" <' + process.env.EMAIL_USER + '>',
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
  const subject = `[Audify] Thông báo xử lý vi phạm bình luận`;

  const html = `
    <div style="font-family: Arial, sans-serif; max-width: 600px; margin: 0 auto; border: 1px solid #e5e7eb; border-radius: 8px; overflow: hidden;">
      <div style="background-color: #dc2626; color: white; padding: 20px; text-align: center;">
        <h2 style="margin: 0;">Thông Báo Xử Lý Vi Phạm Bình Luận</h2>
      </div>
      <div style="padding: 20px;">
        <p>Chào <strong>${userName}</strong>,</p>
        <p>Hệ thống kiểm duyệt Audify đã phát hiện bình luận của bạn vi phạm Quy tắc ứng xử của cộng đồng học tập Audify.</p>
        
        <div style="background-color: #fef2f2; border-left: 4px solid #ef4444; padding: 15px; margin: 20px 0; border-radius: 4px;">
          <p style="margin: 0 0 8px 0;"><strong>Bình luận bị xử lý:</strong> "${commentContent}"</p>
          <p style="margin: 0 0 8px 0;"><strong>Thang điểm vi phạm:</strong> <span style="color: #dc2626; font-weight: bold;">${score}/10</span></p>
          <p style="margin: 0 0 8px 0;"><strong>Lý do vi phạm:</strong> ${reason}</p>
          <p style="margin: 0;"><strong>Hình thức xử phạt:</strong> <span style="color: #991b1b; font-weight: bold;">${penaltyAction}</span></p>
        </div>

        <p>Audify là cộng đồng học tập đặc biệt hỗ trợ người khiếm thị. Vui lòng tôn trọng Quy tắc ứng xử để giữ gìn môi trường học tập văn minh, tôn trọng lẫn nhau.</p>
        <hr style="border: none; border-top: 1px solid #e5e7eb; margin: 20px 0;" />
        <p style="color: #6b7280; font-size: 12px; text-align: center;">Audify - Hệ thống học tập hỗ trợ người khiếm thị</p>
      </div>
    </div>
  `;

  try {
    await transporter.sendMail({
      from: `"Audify System" <${process.env.EMAIL_USER}>`,
      to,
      subject,
      html,
    });
    console.log(`[Violation Email] Sent notice to ${to}`);
  } catch (error) {
    console.error(`[Violation Email] Failed to send email to ${to}:`, error);
  }
}

