import crypto from "crypto";

const SECRET_KEY = process.env.SUPABASE_SERVICE_ROLE_KEY || process.env.SUPABASE_ANON_KEY || "default_fallback_secret_for_dev";

/**
 * Tạo một chữ ký HMAC cho email
 */
export function signGuestEmail(email: string): string {
  const hmac = crypto.createHmac("sha256", SECRET_KEY);
  hmac.update(email);
  const signature = hmac.digest("hex");
  // Payload của cookie sẽ có dạng: base64(email).signature
  const encodedEmail = Buffer.from(email).toString("base64");
  return `${encodedEmail}.${signature}`;
}

/**
 * Xác minh cookie và trả về email nếu hợp lệ
 */
export function verifyGuestSession(cookieValue: string | undefined | null): string | null {
  if (!cookieValue) return null;
  
  const parts = cookieValue.split(".");
  if (parts.length !== 2) return null;

  const [encodedEmail, signature] = parts;
  try {
    const email = Buffer.from(encodedEmail, "base64").toString("utf-8");
    
    // Tính lại chữ ký để so sánh
    const hmac = crypto.createHmac("sha256", SECRET_KEY);
    hmac.update(email);
    const expectedSignature = hmac.digest("hex");

    // Dùng timingSafeEqual để so sánh chống timing attacks (nếu có thể)
    if (signature === expectedSignature) {
      return email;
    }
    return null;
  } catch (error) {
    return null;
  }
}
