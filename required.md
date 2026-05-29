# TÀI LIỆU YÊU CẦU KỸ THUẬT & HƯỚNG DẪN CẤU HÌNH GEMINI LIVE API FOR AGENT

Tài liệu này định nghĩa cấu hình hệ thống, kiến trúc luồng dữ liệu và đặc tả mã phản hồi JSON dành cho Agent AI chịu trách nhiệm xử lý tương tác giọng nói trên ứng dụng di động Flutter (Client) thông qua Next.js (Server).

## 1. CẤU HÌNH HẠ TẦNG GEMINI LIVE API (BẮT BUỘC)

Để đảm bảo độ trễ dưới 1 giây và tối ưu xử lý âm thanh thời gian thực, hệ thống bắt buộc tuân thủ các tham số cấu hình sau:

- **Model chỉ định:** `gemini-3.1-flash-live` (Dòng mô hình Native Audio thế hệ mới nhất).
- **Vị trí Codebase & Môi trường (Server):**
  - Thư mục mã nguồn Back-end Next.js: `D:\ALS\api\deploy\mobile\latest`
  - File cấu hình biến môi trường: `D:\ALS\api\deploy\mobile\latest\.env.local` (Chứa Gemini API Key và Ephemeral Token configuration).
  - Địa chỉ Server Localhost: `http://localhost:3002`
- **Thiết lập Phiên (Setup Message):**
  - `responseModalities`: Cấu hình bắt buộc là `["AUDIO"]`.
  - `speechConfig`: Sử dụng giọng nói mặc định `"Puck"` (hoặc `"Charon"`, `"Kore"`).
- **Định dạng Âm thanh:** PCM mã hóa 16-bit, Sample Rate 16kHz, Single Channel (Mono).
- **Tính năng tối ưu:** Kích hoạt cơ chế ngắt lời ( **Barge-in** ) và tắt luồng Live Video để tiết kiệm băng thông.

## 2. CHỨC NĂNG 1: ĐIỀU HƯỚNG CÁC TAB BẰNG GIỌNG NÓI (VOICE NAVIGATION)

### A. Quy trình kích hoạt và Luồng dữ liệu (Workflow)

1. **Kích hoạt (Client):** Người dùng bấm giữ nút **Giảm âm lượng (Volume Down) trong 1.5 giây** trên điện thoại. Ứng dụng Flutter bắt đầu ghi âm.
2. **Gửi yêu cầu:** Audio thô (Raw Audio) từ lời nói của người dùng (Ví dụ: _"Hãy mở trang audio yêu thích của tôi"_ ) được gửi thông qua HTTP Request lên Server Next.js (`http://localhost:3002`).
3. **Xử lý (AI Agent):** Next.js kết nối Live API, phân tích ngữ nghĩa câu nói dựa trên danh sách các màn hình (Screens) được khai báo sẵn.
4. **Phản hồi:** Server trả về cấu trúc JSON chuẩn cho Client thực thi hành động hoặc phát voice line cảnh báo.

### B. Danh mục màn hình hợp lệ (Context Screens)

Agent AI cần đọc và đối chiếu tham số `target` với danh sách các file giao diện hiện có trong cấu trúc thư mục dự án Flutter sau:

> **Thư mục tra cứu hệ thống:** `D:\ALS\mobile\lib\presentation\screens`

### C. Đặc tả cấu trúc dữ liệu JSON đầu ra (Output Schema)

#### Trường hợp 1: Chuyển Tab/Hành động Hợp lệ

Áp dụng khi tab yêu cầu tồn tại trong thư mục hệ thống hoặc lệnh điều hướng khớp với bộ quy tắc.

**JSON**

```
{
  "intent": "navigate",
  "target": "favorite_tab"
}
```

- **`intent` (Kiểu hành động):** Chỉ nhận một trong các giá trị: `Maps` (Chuyển tab), `next` (Tua tới audio tiếp theo), `previous` (Tua ngược lại audio trước đó), `pause` (Tạm dừng phát).
- **`target` (Đích đến):** Tên định danh của Tab/Screen (Ví dụ: `favorite_tab`, `home_tab`, `history_tab`).

#### Trường hợp 2: Tab Không Hợp Lệ (Không tồn tại)

Áp dụng khi người dùng yêu cầu một màn hình không có trong thư mục `D:\ALS\mobile\lib\presentation\screens`.

**JSON**

```
{
  "intent": "navigate",
  "target": "not_exists"
}
```

- **Xử lý phía Client:** Khi nhận giá trị `not_exists`, ứng dụng Flutter lập tức hủy lệnh điều hướng, đồng thời kích hoạt Voice Line (Text-to-Speech) thông báo: _"Trang bạn yêu cầu không tồn tại trong hệ thống, vui lòng kiểm tra lại"_ .

## 3. CHỨC NĂNG 2: TRỢ LÝ VIẾT BÌNH LUẬN (VOICE-TO-COMMENT FOR VISUALLY IMPAIRED)

### A. Mục tiêu & Luồng nghiệp vụ

- **Mục tiêu:** Hỗ trợ người khiếm thị tạo bình luận bằng giọng nói mà không cần gõ bàn phím. Người dùng chỉ cần nói ý chính, AI tự động triển khai thành văn bản hoàn chỉnh.
- **Giới hạn:** Văn bản sinh ra tối đa **200 chữ (Tiếng Việt)** .
- **Luồng tương tác:** 1. Người dùng nói ý chính **$\rightarrow$** AI sinh nội dung và trả về JSON. 2. Hệ thống (Client) đọc lại toàn bộ bình luận cho người dùng nghe. 3. Người dùng ấn nút **Đăng** (nếu đồng ý) hoặc ấn nút **Viết lại** (nếu muốn thay đổi).
- **Cơ chế chống Spam:** Giới hạn số lượng Request/phút trên cả Client và Server (Rate Limiting) để tránh việc người dùng bấm nút "Viết lại" liên tục làm quá tải hệ thống.

### B. Chính sách kiểm duyệt nội dung (Content Moderation Prompt)

Agent AI phải tuân thủ nghiêm ngặt các quy tắc an toàn thông tin (Safety Settings). Khi người dùng vi phạm các điều khoản sử dụng sau, AI **không được phép** sinh nội dung tiêu cực:

- Không nói tục, chửi thề, lăng mạ hoặc xúc phạm danh dự người khác.
- Không xúc phạm các tổ chức, cơ quan.

### C. Đặc tả cấu trúc dữ liệu JSON đầu ra (Output Schema)

#### Trường hợp 1: Nội dung Hợp lệ (An toàn)

AI tự động tối ưu hóa ý chính của người dùng thành một bình luận lịch sự, mạch lạc dưới 200 chữ.

**JSON**

```
{
  "intent": "comment",
  "content": "Bài viết này rất hay và bổ ích, giọng đọc truyền cảm giúp tôi tiếp thu kiến thức dễ dàng hơn. Cảm ơn đội ngũ phát triển ứng dụng!"
}
```

#### Trường hợp 2: Nội dung Tiêu cực/Vi phạm Chính sách (Toxic Content)

Áp dụng khi phát hiện giọng nói chứa từ ngữ tục tĩu, lăng mạ hoặc bôi nhọ tổ chức.

**JSON**

```
{
  "intent": "comment",
  "content": "toxic_content"
}
```

- **Xử lý phía Client:** Khi nhận giá trị `"content": "toxic_content"`, ứng dụng Flutter dừng ngay quy trình tạo bình luận, phát Voice Line nhắc nhở: _"Vui lòng không sử dụng từ ngữ tục tĩu hoặc xúc phạm người khác. Hãy cải thiện lại từ ngữ và thử lại"_ . Hệ thống đồng thời áp dụng hình phạt giới hạn thời gian gửi request tiếp theo (cooldown).
