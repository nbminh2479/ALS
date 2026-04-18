# als_mobile

Learning app for visually impaired users

## Cấu hình môi trường cho mobile

Flutter mobile không đọc biến môi trường hệ điều hành lúc runtime như backend.
Với mobile, cách chuẩn là truyền cấu hình lúc build/run qua dart-define.

### 1) Tạo file cấu hình local

Copy file mẫu:

config/env/app_config.example.json

thành file riêng của bạn, ví dụ:

config/env/app_config.dev.json

Rồi điền giá trị thật cho các khóa:

- SUPABASE_URL
- SUPABASE_ANON_KEY
- GOOGLE_AUTH_REDIRECT_URL
- GOOGLE_WEB_CLIENT_ID

Lưu ý: file app_config.dev.json đã được ignore trong git.

### 2) Chạy app với dart-define-from-file

flutter run --dart-define-from-file=config/env/app_config.dev.json

Shortcut ngắn trong terminal (đang ở thư mục mobile):

dev.bat

### 3) Build release

flutter build apk --release --obfuscate --split-debug-info=build/symbols --dart-define-from-file=config/env/app_config.prod.json

## Lưu ý bảo mật quan trọng

- SUPABASE_URL và SUPABASE_ANON_KEY là thông tin public cho client app, không phải secret.
- Người dùng cuối vẫn có thể trích xuất chuỗi từ app đã build (kể cả khi dùng dart-define).
- Tuyệt đối không đưa service_role hoặc secret key vào mobile app.
- Bảo mật thực tế cần dựa vào RLS policy, JWT, rate limit, và logic nhạy cảm đặt ở backend/edge function.
