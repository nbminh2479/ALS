# 📚 TỔNG QUAN CẤU TRÚC MÃ NGUỒN VÀ BẢN ĐỒ SƠ ĐỒ HỆ THỐNG ALS

> **Dự án tốt nghiệp:**  Audify Learning & Community Platform for Visually Impaired Users
> **Repository:** `nbminh2479/ALS`
> **Mục đích tài liệu:** Hướng dẫn tra cứu toàn diện cấu trúc mã nguồn, vị trí sơ đồ, kiến trúc kỹ thuật và cơ chế hoạt động phục vụ bảo vệ đồ án tốt nghiệp.

---

## 🗺️ PHẦN 1: MỤC LỤC & BẢN ĐỒ TRA CỨU SƠ ĐỒ THIẾT KẾ (DIAGRAM INDEX)

Khi cần tra cứu hình ảnh, sơ đồ để chèn vào slide hoặc báo cáo luận văn, sử dụng các đường dẫn sau:

| Loại sơ đồ / Tài liệu                              | Tên file / Đường dẫn                                                                                                                          | Mô tả chi tiết & Cách sử dụng                                                                                                                                                                                                                                                                    |
| :------------------------------------------------------- | :------------------------------------------------------------------------------------------------------------------------------------------------- | :----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Sơ đồ Lớp UML (Class Diagram)**              | [`class_diagram.drawio.html`](file:///d:/ALS/class_diagram.drawio.html)                                                                           | File HTML chứa mã nguồn XML Draw.io tích hợp sẵn giao diện xem tương tác, zoom/pan. Thể hiện các Class cốt lõi:`systemUser`, `user`, `contentCreator`, `contentReviewer`, `admin`, `audio`, `topic`, `playlist`, `quizQuestion`, `rating`, `comment`, `follow`. |
| **Sơ đồ CSDL Tương tác (ERD Visualizer)**    | [`database_diagram_visualizer.html`](file:///d:/ALS/database_diagram_visualizer.html)                                                             | File HTML tương tác hiển thị toàn bộ**29 bảng** PostgreSQL trên Supabase, có màu sắc phân nhóm nghiệp vụ (User, Content, Interaction, Admin, Community), hỗ trợ Dark/Light mode và chụp ảnh canvas chất lượng cao.                                                       |
| **Sơ đồ Use Case Người Dùng & CTV**          | [`usecase CTV+USEr.png`](<file:///d:/ALS/usecase%20CTV+USEr.png>)                                                                                 | Sơ đồ Use Case trực quan thể hiện các luồng tác vụ của Độc giả (User/Học viên khiếm thị) và Tác giả nội dung (Content Creator / Chủ kênh).                                                                                                                                     |
| **Sơ đồ Use Case Quản Trị & Duyệt Bài**     | [`usecase admin.png`](<file:///d:/ALS/usecase%20admin.png>)                                                                                       | Sơ đồ Use Case thể hiện tác vụ của Quản trị viên (Admin) và Người kiểm duyệt (Content Reviewer).                                                                                                                                                                                       |
| **Tài liệu Chi tiết Schema CSDL (Markdown)**    | [`database-cau-truc.md`](file:///d:/ALS/database-cau-truc.md) và [`website/database-schema.md`](file:///d:/ALS/website/database-schema.md)      | Chi tiết 29 bảng, kiểu dữ liệu từng cột, khóa chính (PK), khóa ngoại (FK) và toàn bộ 50+ chính sách bảo mật tầng hàng (**Row Level Security - RLS Policies**).                                                                                                               |
| **Tài liệu & Sơ đồ Toán học Mô hình ML**  | [`api/deploy/fastapi/RANDOM_FOREST_EXPLANATION.md`](file:///d:/ALS/api/deploy/fastapi/RANDOM_FOREST_EXPLANATION.md) (kèm `.html` và `.pdf`) | Giải thích chi tiết thuật toán Random Forest Regressor, công thức tính MSE Reduction, cơ chế 2 lớp ngẫu nhiên (Bootstrap + Random Subspace), quy trình Ranking 4 tầng và kỹ thuật Gumbel-Softmax Perturbation.                                                                       |
| **Tổng kết 16 Nâng cấp & Hệ thống Đua Top** | [`website/TONG_KET_CAP_NHAT_HE_THONG_ALS.md`](file:///d:/ALS/website/TONG_KET_CAP_NHAT_HE_THONG_ALS.md)                                           | Tài liệu tổng kết chi tiết 16 tính năng lớn: Inter-Community Season Racing, Công thức tính XP Audio, Rank Tier Level-up Reset, Bộ công cụ trọng tài Admin.                                                                                                                             |

---

## 🏛️ PHẦN 2: KIẾN TRÚC TỔNG THỂ HỆ THỐNG (SYSTEM ARCHITECTURE)

Hệ thống ALS được thiết kế theo kiến trúc phân tán hiện đại gồm 4 tầng chính:

```
                               ┌────────────────────────────────────────┐
                               │           NGƯỜI DÙNG CUỐI              │
                               │  - Học viên khiếm thị (Mobile App)     │
                               │  - Chủ kênh / Creator (Web Portal)     │
                               │  - Admin / Reviewer (Web Portal)       │
                               └──────────────────┬─────────────────────┘
                                                  │
                   ┌──────────────────────────────┴──────────────────────────────┐
                   ▼                                                             ▼
┌──────────────────────────────────────┐                      ┌──────────────────────────────────────┐
│       FLUTTER MOBILE CLIENT          │                      │        NEXT.JS 15 WEB PORTAL         │
│  - Clean Architecture (Core/Data/UI) │                      │  - App Router, React 19, TypeScript  │
│  - Accessibility Engine              │                      │  - Dashboard Admin, Creator, Reviewer│
│  - Hardware Gesture (Volume Down)    │                      │  - Public Role Application & Lookup  │
│  - AI Voice Assistant Controller     │                      │  - SSR/SSG Landing Page              │
└──────────────────┬───────────────────┘                      └──────────────────┬───────────────────┘
                   │                                                             │
                   │ HTTPS / WSS                                                 │ HTTPS / API Routes
                   ▼                                                             ▼
┌────────────────────────────────────────────────────────────────────────────────────────────────────┐
│                                   HỆ THỐNG DỊCH VỤ BACKEND & AI                                     │
│                                                                                                    │
│  ┌───────────────────────────────┐  ┌───────────────────────────────┐  ┌────────────────────────┐  │
│  │     FASTAPI ML MICROSERVICE   │  │       GOOGLE GEMINI AI        │  │     SUPABASE CLOUD     │  │
│  │ - Random Forest Regressor     │  │ - Đánh giá CV tuyển dụng CTV  │  │ - PostgreSQL CSDL      │  │
│  │ - 4-Tier Ranking Pipeline     │  │ - Kiểm duyệt bình luận độc hại│  │ - Row Level Security   │  │
│  │ - Gumbel Diversity & MMR      │  │ - Tự động tạo phản hồi Creator│  │ - Storage Bucket Audio │  │
│  │ - Fast inference (<50ms)      │  │ - Đánh giá vi phạm quy chế    │  │ - Auth & Realtime      │  │
│  └───────────────────────────────┘  └───────────────────────────────┘  └────────────────────────┘  │
└────────────────────────────────────────────────────────────────────────────────────────────────────┘
```

---

## 📁 PHẦN 3: BẢN ĐỒ CHI TIẾT CẤU TRÚC MÃ NGUỒN (DIRECTORY BREAKDOWN)

### 1. Thư mục gốc (`d:\ALS\`)

```
d:\ALS\
├── .vscode/                             # Cấu hình IDE Visual Studio Code
├── api/                                 # Phân hệ Trí tuệ Nhân tạo & Microservice FastAPI
│   ├── deploy/fastapi/                  # Mã nguồn triển khai FastAPI phục vụ dự đoán Realtime
│   │   ├── main.py                      # FastAPI App, định nghĩa API /predict, Middleware logging
│   │   ├── inference.py                 # Pipeline dự đoán 4 tầng, chấm điểm và đa dạng hóa Gumbel
│   │   ├── trainning_model.py           # Kịch bản huấn luyện mô hình Random Forest Regressor từ CSV
│   │   ├── test_api.py                  # Unit test cho FastAPI endpoint
│   │   ├── test_diversity.py            # Kiểm thử độ đa dạng kết quả gợi ý
│   │   ├── test_recommendation_evaluation.py # Đánh giá độ chính xác (MSE, MAE, R2-score)
│   │   ├── recommendation_pairs_v2_fixed.csv # Bộ dữ liệu huấn luyện hành vi chuyển tiếp bài nghe
│   │   ├── models/                      # Chứa file model đã lưu (.pkl)
│   │   │   ├── recommendation_ranking_model_v2.pkl     # Trọng số mô hình Random Forest
│   │   │   └── recommendation_ranking_artifacts_v2.pkl # Metadata, feature names, topic mappings
│   │   ├── RANDOM_FOREST_EXPLANATION.md # Tài liệu lý thuyết thuật toán Random Forest
│   │   ├── Dockerfile                   # Containerization đóng gói API chạy Docker
│   │   └── requirements.txt             # Danh sách thư viện Python (fastapi, uvicorn, scikit-learn, joblib)
│   └── ml/                              # Thư mục lưu trữ dataset và model phiên bản gốc
│       ├── datasets/                    # File dữ liệu CSV gốc
│       └── models/                      # Checkpoint mô hình
├── mobile/                              # Ứng dụng di động Flutter dành cho người khiếm thị
│   ├── android/ & ios/                  # Cấu hình Native nền tảng Android & iOS
│   ├── assets/                          # Tài nguyên hình ảnh, âm thanh thông báo
│   ├── config/                          # Cấu hình môi trường (app_config.dev.json, app_config.prod.json)
│   ├── lib/                             # Mã nguồn chính viết bằng Dart
│   │   ├── accessibility/               # 🌟 BỘ LÕI TRỢ NĂNG DÀNH CHO NGƯỜI KHIẾM THỊ
│   │   │   ├── gestures/
│   │   │   │   └── volume_button_detector.dart # Bắt sự kiện giữ nút Giảm âm lượng (Volume Down 1.5s)
│   │   │   ├── voice_action_executor.dart      # Bộ thực thi hành động từ lệnh giọng nói AI
│   │   │   ├── voice_command_controller.dart   # Quản lý vòng đời Voice Command (Mic, STT, gửi Server)
│   │   │   ├── app_context_collector.dart      # Thu thập ngữ cảnh màn hình hiện tại để AI hiểu lệnh
│   │   │   ├── system_settings_manager.dart    # Quản lý cài đặt TTS (tốc độ đọc, cao độ, rung haptic)
│   │   │   ├── global_audio_controller.dart    # Điều khiển trình phát nhạc toàn cục
│   │   │   └── global_search_controller.dart   # Điều khiển tìm kiếm bằng giọng nói
│   │   ├── config/routes/app_routes.dart       # Quản lý định tuyến màn hình trong app
│   │   ├── core/                               # Các dịch vụ dùng chung và hạ tầng mạng
│   │   │   ├── errors/                         # Xử lý ngoại lệ và lỗi mạng
│   │   │   ├── network/                        # HTTP Client, Interceptor
│   │   │   ├── services/
│   │   │   │   ├── supabase_service.dart       # Kết nối CSDL Supabase, Auth, Storage
│   │   │   │   ├── community_service.dart      # Xử lý nghiệp vụ Cộng đồng, Đua top, Lộ trình, Nhiệm vụ
│   │   │   │   ├── voice_command_service.dart  # Giao tiếp API Voice Assistant Backend
│   │   │   │   ├── home_data_cache.dart        # Bộ nhớ đệm dữ liệu trang chủ (Offline caching)
│   │   │   │   ├── interaction_tracker.dart    # Ghi nhận log tương tác để huấn luyện mô hình gợi ý
│   │   │   │   ├── notification_service.dart   # Quản lý thông báo đẩy (FCM / Local)
│   │   │   │   ├── onboarding_service.dart     # Quản lý trạng thái hướng dẫn người dùng mới
│   │   │   │   └── tts_service.dart            # Chuyển văn bản thành giọng nói Text-to-Speech
│   │   │   └── utils/app_navigator.dart        # Điều hướng toàn cục không cần BuildContext
│   │   ├── data/                               # Tầng Dữ liệu (Data Layer)
│   │   │   ├── datasources/                    # Nguồn cấp dữ liệu Remote (Supabase) và Local (Cache)
│   │   │   ├── models/                         # Data Transfer Objects (DTO) ánh xạ JSON
│   │   │   │   ├── lesson_model.dart           # Model bài học audio
│   │   │   │   ├── topic_model.dart            # Model chủ đề
│   │   │   │   ├── quiz_model.dart             # Model bài kiểm tra
│   │   │   │   ├── quiz_question_model.dart    # Model câu hỏi quiz
│   │   │   │   ├── comment_model.dart          # Model bình luận
│   │   │   │   ├── playlist_model.dart         # Model danh sách phát
│   │   │   │   ├── profile_model.dart          # Model hồ sơ người dùng
│   │   │   │   └── notification_model.dart     # Model thông báo
│   │   │   └── repositories/                   # Triển khai Repository Pattern
│   │   ├── domain/                             # Tầng Nghiệp vụ cốt lõi (Domain Layer)
│   │   │   ├── entities/                       # Các thực thể nghiệp vụ độc lập
│   │   │   ├── repositories/                   # Khai báo Interface Repository
│   │   │   └── usecases/                       # Các Use Case nghiệp vụ độc lập
│   │   ├── presentation/                       # Tầng Giao diện người dùng (Presentation Layer)
│   │   │   ├── providers/                      # Quản lý State (ChangeNotifier / Provider)
│   │   │   ├── screens/                        # Các màn hình chức năng:
│   │   │   │   ├── audio/                      # Màn hình phát Audio Player, khóa tua, lời thoại
│   │   │   │   ├── auth/                       # Đăng nhập, đăng ký bằng giọng nói / form
│   │   │   │   ├── channel/                    # Trang Kênh của Creator, nút Theo dõi
│   │   │   │   ├── community/                  # Trang Cộng đồng, Bảng xếp hạng Season, Tháp vinh danh
│   │   │   │   ├── favorite/                   # Danh sách bài học yêu thích
│   │   │   │   ├── history/                    # Lịch sử nghe và tiến độ hoàn thành
│   │   │   │   ├── home/                       # Trang chủ, gợi ý bài học cá nhân hóa, điểm danh streak
│   │   │   │   ├── lesson/                     # Chi tiết bài học, danh sách bài theo topic
│   │   │   │   ├── notification/               # Danh sách thông báo
│   │   │   │   ├── onboarding/                 # Màn hình làm quen âm thanh cho người khiếm thị
│   │   │   │   ├── playlist/                   # Quản lý danh sách phát cá nhân
│   │   │   │   ├── profile/                    # Thông tin tài khoản, thống kê XP
│   │   │   │   ├── quiz/                       # Làm bài trắc nghiệm tương tác âm thanh
│   │   │   │   ├── search/                     # Tìm kiếm bài học bằng giọng nói
│   │   │   │   ├── settings/                   # Cài đặt tốc độ đọc TTS, theme tương phản cao
│   │   │   │   └── splash/                     # Màn hình khởi động ứng dụng
│   │   │   └── widgets/                        # Các Widget tái sử dụng (GlobalVoiceWrapper, ConfirmDialog)
│   │   └── main.dart                           # Điểm khởi chạy ứng dụng Flutter
│   └── pubspec.yaml                            # Khai báo dependency (just_audio, speech_to_text, record, supabase_flutter)
├── website/                             # Cổng thông tin Web Quản trị & Tác giả nội dung (Next.js 15)
│   ├── src/
│   │   ├── app/
│   │   │   ├── (auth)/                         # Nhóm route xác thực (Đăng nhập, Quên mật khẩu, Callback)
│   │   │   ├── (dashboard)/                    # Nhóm route quản trị và vận hành
│   │   │   │   ├── admin/                      # Dashboard dành cho Quản trị viên cấp cao:
│   │   │   │   │   ├── users/                  # Quản lý tài khoản, phân quyền, khóa nick
│   │   │   │   │   ├── topics/                 # Quản lý cây phân cấp chủ đề học tập
│   │   │   │   │   ├── reviews/                # Kiểm duyệt bài học audio của Creator gửi lên
│   │   │   │   │   ├── seasons/                # Quản trị Mùa giải Đua top, đóng băng, thưởng/phạt XP
│   │   │   │   │   ├── complaints/             # Tiếp nhận và giải quyết khiếu nại của Creator
│   │   │   │   │   ├── reports/                # Xử lý báo cáo vi phạm nội dung và bình luận
│   │   │   │   │   └── settings/               # Cấu hình tham số toàn hệ thống
│   │   │   │   ├── creator/                    # Dashboard dành cho Tác giả nội dung (Chủ kênh):
│   │   │   │   │   ├── community/              # Quản lý Cộng đồng, xem danh sách hội viên, kick vi phạm
│   │   │   │   │   ├── lessons/                # Upload bài học audio, cấu hình cấm tua, tạo quiz
│   │   │   │   │   ├── roadmaps/               # Xây dựng Lộ trình học tập và tạo Chặng bài học
│   │   │   │   │   └── analytics/              # Thống kê lượt nghe, điểm đánh giá, biểu đồ tăng trưởng
│   │   │   │   └── layout.tsx                  # Layout Dashboard chung với Sidebar, Navbar, Breadcrumb
│   │   │   ├── (public)/                       # Nhóm trang công khai không cần đăng nhập
│   │   │   │   ├── apply-role/                 # Đăng ký tuyển dụng CTV (Upload CV PDF/ảnh, phân tích AI)
│   │   │   │   └── lookup/                     # Tra cứu tiến độ xét duyệt đơn ứng tuyển qua mã code
│   │   │   ├── api/                            # Backend API Handlers (Next.js Serverless Routes)
│   │   │   │   ├── admin/                      # API quản trị: /seasons, /freeze, /adjust-points
│   │   │   │   ├── applications/               # API xử lý đơn ứng tuyển, gửi mã OTP email, gọi Gemini
│   │   │   │   ├── comments/                   # API bình luận, gọi Gemini kiểm duyệt và auto-reply
│   │   │   │   ├── communities/                # API tham gia, rời kênh, tính điểm season, kick hội viên
│   │   │   │   ├── creator/                    # API cho Creator: upload bài học, tạo quiz, thống kê
│   │   │   │   ├── cron/                       # API tự động định kỳ: auto-reply worker, dọn rác
│   │   │   │   ├── lessons/                    # API CRUD bài học audio, duyệt bài, tính sao
│   │   │   │   └── topics/                     # API danh mục chủ đề phân cấp
│   │   │   ├── HomeClient.tsx                  # Giao diện Landing Page chính (Sóng âm 60fps, Glassmorphism)
│   │   │   ├── layout.tsx                      # Root Layout trang web
│   │   │   └── globals.css                     # Thiết lập CSS Tokens, Dark mode, Animation Keyframes
│   │   ├── components/                         # Các UI Component React tái sử dụng
│   │   │   ├── admin/                          # Component dành riêng cho trang Admin
│   │   │   ├── creator/                        # Component danh sách bài, form tạo lộ trình
│   │   │   ├── ui/                             # Thư viện UI chuẩn: ConfirmModal, Toast, Skeleton, Table
│   │   │   └── audio/                          # Trình nghe audio kiểm tra trước trên web
│   │   └── lib/                                # Các hàm tiện ích và kết nối dịch vụ
│   │       ├── gemini.ts                       # Tích hợp Google Gemini AI (Phân tích CV, Kiểm duyệt bình luận)
│   │       ├── email.ts                        # Gửi email xác thực OTP và thông báo trúng tuyển (Resend API)
│   │       ├── autoReply.ts                    # Xử lý tự động trả lời bình luận thông minh
│   │       ├── moderation.ts                   # Quy tắc kiểm duyệt ngôn từ độc hại
│   │       └── supabase/                       # Supabase Server Client & Client Component Client
│   ├── package.json                            # Danh sách thư viện Web (Next 15, React 19, @google/genai)
│   └── tailwind.config.ts                      # Cấu hình TailwindCSS
├── class_diagram.drawio.html                    # 📊 Sơ đồ UML Class tương tác
├── database_diagram_visualizer.html             # 📊 Sơ đồ CSDL 29 bảng tương tác
├── database-cau-truc.md                         # 📝 Báo cáo Cấu trúc CSDL & RLS
├── usecase CTV+USEr.png                         # 🖼️ Sơ đồ Use Case Độc giả & CTV
├── usecase admin.png                            # 🖼️ Sơ đồ Use Case Admin & Reviewer
└── run-mobile-dev.bat                           # Script khởi động nhanh Mobile môi trường dev
```

---

## ⚙️ PHẦN 4: CHI TIẾT CÁC CƠ CHẾ KỸ THUẬT NỔI BẬT

### 1. Phân hệ Gợi ý Bài học (AI Recommendation Engine)

- **Mô hình cốt lõi:** `RandomForestRegressor` kết hợp với tập hợp 150 cây quyết định (Ensemble of 150 Decision Trees).
- **Mục tiêu dự đoán:** Ước lượng giá trị liên tục $\text{rec\_rate} \in [0.0, 1.0]$ đại diện cho xác suất người khiếm thị tiếp tục nghe chủ đề ứng viên sau khi hoàn thành chủ đề hiện tại.
- **Pipeline 4 tầng (4-Tier Ranking):**
  1. **Candidate Tiering:** Nhóm ứng viên theo 3 tầng (Cùng chủ đề cha $\rightarrow$ Chuyển tiếp ưu tiên $\rightarrow$ Toàn bộ hệ thống).
  2. **Relevance Scoring:** Chấm điểm mức độ tương quan bằng mô hình hồi quy.
  3. **Diversity Layer (Gumbel-Softmax Perturbation):** Bổ sung nhiễu $S_{\text{perturbed}} = \text{Score} + \tau \cdot \text{Gumbel\_Noise}$ nhằm tránh lặp chủ đề và tăng tính phong phú.
  4. **Client Delivery:** Trả về danh sách `topic_id` cho ứng dụng Mobile truy vấn bài học thực tế từ Supabase.

### 2. Phân hệ Trợ năng Giọng nói (Voice-First Accessibility Engine)

- **Cơ chế kích hoạt phần cứng:** Lắng nghe phím vật lý **Volume Down (giữ 1.5 giây)** thông qua `VolumeButtonDetector`, cho phép người khiếm thị ra lệnh ngay cả khi không thể nhìn màn hình.
- **Trợ lý giọng nói thông minh:** `VoiceCommandController` kết hợp `AppContextCollector` để tự động nhận diện màn hình đang đứng (trang chủ, bài học, quiz, playlist) và chuyển đổi thành hành động cụ thể thông qua `VoiceActionExecutor`.
- **Hỗ trợ đa tác vụ:** Tự động phát âm thanh xác nhận (Earcons), rung phản hồi Haptic và đọc to phản hồi bằng Text-to-Speech (TTS).

### 3. Phân hệ Gamification & Thi Đua Mùa Giải (Community Season Racing)

- **Thể thức Guild vs Guild:** Các thành viên trong cùng một Kênh/Cộng đồng cùng nhau nghe bài học để tích điểm XP chung cho Cộng đồng.
- **Công thức tính điểm XP Audio:**
  $$
  \text{XP} = \text{Math.round}(\text{Thời lượng giây} \times 1.9)
  $$
- **Cơ chế chống gian lận (Anti-grinding Cap):** Giới hạn tối đa **15,000 XP / ngày / người dùng**.
- **Cơ chế Reset Cấp độ (Tier Level-up Reset):** Khi cộng đồng đạt đủ XP để thăng hạng (Đồng $\rightarrow$ Bạc $\rightarrow$ Vàng $\rightarrow$ Bạch Kim $\rightarrow$ Kim Cương), điểm thăng hạng được reset về 0 để mở khóa thử thách mới, trong khi tổng điểm thi đua mùa giải vẫn được bảo toàn.

### 4. Phân hệ Trí tuệ Nhân tạo Gemini (GenAI HR & Moderation)

- **Tuyển dụng CTV tự động (`analyzeCV`):** Tự động đọc file CV PDF/Ảnh, trích xuất kinh nghiệm và chấm điểm độ phù hợp dựa trên các tiêu chí giáo dục đặc biệt (kinh nghiệm làm việc với người khiếm thị, giọng đọc podcast truyền cảm, kỹ năng diễn đạt âm thanh).
- **Kiểm duyệt bình luận tự động (`moderateComment`):** Đánh giá mức độ độc hại (Toxicity), phân tích nguyên nhân và tự động gắn cờ vi phạm hoặc cảnh báo người dùng.
- **Tự động phản hồi thông minh (`generateAutoReply`):** Hỗ trợ Chủ kênh phản hồi bình luận của học viên một cách ân cần, mang tính sư phạm cao.
