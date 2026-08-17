# HƯỚNG DẪN CHI TIẾT THUẬT TOÁN RANDOM FOREST & HỆ THỐNG GỢI Ý AUDIO

**Dành cho:** Chuyên viên / Sinh viên ngành **Hệ thống thông tin (Information Systems)**
**Tác giả:** Giảng viên Hướng dẫn AI & Hệ thống Đề xuất (Recommendation Systems)

---

## 👨‍🏫 LỜI MỞ ĐẦU TỪ GIẢNG VIÊN

Chào bạn! Bài giảng này bổ sung chi tiết về **Bản chất phép hồi quy trong hệ thống ALS: Mô hình Hồi quy dự đoán con số gì, con số đó dùng để làm gì, và quy trình 4 tầng Ranking từ con số đó để đưa ra danh sách gợi ý cuối cùng cho ứng dụng Mobile**.

---

## 🎯 1. BẢN CHẤT MÔ HÌNH HỒI QUY (RANDOM FOREST REGRESSOR) TRONG HỆ THỐNG ALS

Trong file `trainning_model.py`, chúng ta sử dụng `RandomForestRegressor`. Khác với bài toán phân loại nhị phân (0 hoặc 1), mô hình Hồi quy thực hiện dự đoán một **con số thực liên tục**.

### ❓ 1. Mô Hình Hồi Quy Dự Đoán Ra Con Số Gì?

Mô hình dự đoán giá trị **`rec_rate` (Recommendation Rate / Tỷ lệ chuyển tiếp liên quan)** có giá trị nằm trong khoảng $[0.0, 1.0]$:

$$
\text{rec\_rate}(Topic_{nguồn}, Topic_{ứng\_viên}) = \frac{\text{Số lần người dùng chọn nghe } Topic_{ứng\_viên} \text{ ngay sau } Topic_{nguồn}}{\text{Tổng số lần nghe } Topic_{nguồn}}
$$

* **Ví dụ thực tế**:
  * Người khiếm thị vừa nghe xong *Topic 12: Giặt và phân loại quần áo*.
  * Mô hình Hồi quy sẽ dự đoán `rec_rate` cho các chủ đề ứng viên:
    * *Topic 10 (Giặt quần áo bằng máy)*: $\hat{y} = \mathbf{0.935}$ (Rất cao)
    * *Topic 9 (Nấu ăn an toàn)*: $\hat{y} = \mathbf{0.812}$ (Khá cao)
    * *Topic 28 (Sách nói & Podcast)*: $\hat{y} = \mathbf{0.450}$ (Trung bình)
    * *Topic 31 (Kỹ năng phỏng vấn)*: $\hat{y} = \mathbf{0.120}$ (Rất thấp)

---

### ❓ 2. Con Số Điểm Số Đó Dùng Để Làm Gì?

Con số `rec_rate` ($\hat{y}$) đóng vai trò là **Thước đo định lượng Mức độ tương quan (Relevance Score)**:

1. **Định lượng sức hút**: Đo lường xác suất một người khiếm thị sẽ muốn nghe tiếp chủ đề ứng viên dựa trên hành vi lịch sử của cộng đồng.
2. **Cơ sở để So sánh & Xếp hạng**: Làm dữ liệu đầu vào cho Thuật toán Xếp hạng (Ranking Algorithm) để so sánh xem giữa 50 chủ đề khác nhau trong hệ thống, chủ đề nào đáng được giới thiệu hơn.

---

## 🏆 3. QUY TRÌNH 4 TẦNG RANKING & TẠO KẾT QUẢ GỢI Ý (RANKING PIPELINE)

Từ con số dự đoán `rec_rate` của Random Forest, hệ thống thực hiện qua **4 tầng xử lý nối tiếp** để đưa ra danh sách gợi ý cuối cùng cho ứng dụng Mobile:

```
                  [ BÀI AUDIO ĐANG NGHE: Topic ID = 12 ]
                                    │
                                    ▼
┌────────────────────────────────────────────────────────────────────────┐
│ TẦNG 1: PHÂN TẦNG ỨNG VIÊN (CANDIDATE TIERING)                         │
│  - Tier 1: Các chủ đề cùng nhóm cha (Same Parent Group)                │
│  - Tier 2: Các nhóm chủ đề chuyển tiếp ưu tiên (Transition Parents)     │
│  - Tier 3: Các chủ đề khác còn lại trong hệ thống                      │
└──────────────────────────────────┬─────────────────────────────────────┘
                                   │
                                   ▼
┌────────────────────────────────────────────────────────────────────────┐
│ TẦNG 2: CHẤM ĐIỂM HỒI QUY BẰNG RANDOM FOREST (RELEVANCE SCORING)       │
│  - Dự đoán điểm Score (y) liên tục cho từng ứng viên                  │
│  - Tạo bảng xếp hạng điểm gốc (Base Score Matrix)                      │
└──────────────────────────────────┬─────────────────────────────────────┘
                                   │
                                   ▼
┌────────────────────────────────────────────────────────────────────────┐
│ TẦNG 3: ĐA DẠNG HÓA & LẤY MẪU (GUMBEL-TOP-K & MMR DIVERSITY LAYER)    │
│  - Cộng nhiễu Gumbel: S_perturbed = Score + Temp * Gumbel_Noise        │
│  - Xếp hạng theo S_perturbed giảm dần -> Chọn Top K (K = 8)            │
│  - Bỏ sort_index() để giữ thứ tự linh hoạt                            │
└──────────────────────────────────┬─────────────────────────────────────┘
                                   │
                                   ▼
┌────────────────────────────────────────────────────────────────────────┐
│ TẦNG 4: PHẢN HỒI MOBILE & TRUY VẤN SUPABASE DATABASE                   │
│  - FastAPI phản hồi JSON: {"recommendations": [{"topic_id": 10}, ...]} │
│  - Mobile Flutter App dùng topic_id lọc trong Supabase bảng 'lessons'  │
│  - Hiển thị bài nghe audio thực tế (Link MP3, Tiêu đề, Hình ảnh)       │
└────────────────────────────────────────────────────────────────────────┘
```

---

## 📚 4. TỪ ĐIỂN THUẬT NGỮ KHOA HỌC MÁY TÍNH CỐT LÕI (CSo / ML DICTIONARY)

| Thuật Ngữ CS/ML                          | Khái Niệm Khoa Học                                                                                                         | Giải Thích Trực Quan Cho Dân HTTT                                                                                                                    |
| :----------------------------------------- | :---------------------------------------------------------------------------------------------------------------------------- | :------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **RandomForestRegressor**            | Mô hình hồi quy rừng cây quyết định dự đoán số thực liên tục.                                                  | **"Bộ tính điểm tương quan"**: Tính điểm số từ 0.0 đến 1.0 thể hiện mức độ muốn nghe tiếp.                                     |
| **Relevance Score ($\hat{y}$)**    | Giá trị điểm số hồi quy dự báo cho từng cặp chủ đề.                                                              | **"Điểm phù hợp"**: Bài điểm 0.935 ưu tiên hơn bài 0.120.                                                                               |
| **Overfitting**                      | Hiện tượng mô hình quá khớp dữ liệu huấn luyện (Training data), mất khả năng tổng quát hóa (Generalization). | **"Học vẹt"**: Sinh viên học thuộc lòng từng câu chữ đề thi cũ, khi gặp đề thi thật với số liệu mới thì làm sai hoàn toàn. |
| **Overtraining**                     | Quá trình ép mô hình học quá nhiều vòng lặp hoặc cây mọc quá sâu dẫn đến Overfitting.                       | **"Học quá đà / Ép học dồn"**: Ép sinh viên giải đi giải lại 1,000 lần đúng 10 bài tập mẫu.                                     |
| **Underfitting**                     | Mô hình quá đơn giản, chưa học đủ cấu trúc ẩn của dữ liệu.                                                    | **"Học sơ sài"**: Sinh viên chỉ đọc lướt bìa sách, vào phòng thi không biết làm bài.                                              |
| **Ensemble Learning**                | Phương pháp kết hợp nhiều mô hình yếu (Weak Learners) thành mô hình mạnh (Strong Learner).                       | **"Trí tuệ tập thể"**: Hỏi ý kiến của 150 chuyên gia rồi lấy số đông, tốt hơn nghe theo 1 người.                                 |
| **Bagging (Bootstrap Aggregating)**  | Kỹ thuật chia dữ liệu thành nhiều tập con ngẫu nhiên có hoàn lại để huấn luyện các mô hình song song.      | **"Chia nhỏ tài liệu"**: Giao cho 150 sinh viên, mỗi người đọc ngẫu nhiên một vài chương sách khác nhau rồi tổng hợp lại.     |
| **Gumbel-Softmax Perturbation**      | Kỹ thuật thêm nhiễu ngẫu nhiên phân bố Gumbel vào điểm số dự báo để tạo tính đa dạng.                     | **"Xoay xở linh hoạt"**: Giúp danh sách hiển thị tự động biến đổi vị trí mà không làm mất đi các bài nghe tốt nhất.         |
| **MMR (Maximal Marginal Relevance)** | Thuật toán tối ưu đa mục tiêu: vừa tối đa hóa độ liên quan vừa tối đa hóa độ đa dạng cận biên.        | **"Tránh trùng lặp chủ đề"**: Không giới thiệu 5 bài liên tiếp cùng 1 chủ đề hẹp.                                                 |

---

## 📐 5. TOÁN HỌC & CƠ CHẾ CHI TIẾT CỦA RANDOM FOREST REGRESSOR

### A. Công Thức Đánh Giá Độ Rẽ Nhánh (Variance Reduction / MSE Reduction)

Tại mỗi nút của cây quyết định, mô hình tính toán độ lệch bình phương trung bình (Mean Squared Error - MSE) để tìm điểm cắt tối ưu (Cut Point):

$$
\text{MSE}(N) = \frac{1}{|N|} \sum_{i \in N} (y_i - \bar{y}_N)^2
$$

$$
\Delta \text{MSE} = \text{MSE}(N) - \left( \frac{|N_{\text{Trái}}|}{|N|} \text{MSE}(N_{\text{Trái}}) + \frac{|N_{\text{Phải}}|}{|N|} \text{MSE}(N_{\text{Phải}}) \right)
$$

---

### B. Cơ Chế 2 Lớp Ngẫu Nhiên (Double Randomization in Random Forest)

```
                       ┌───────────────────────────────┐
                       │ DỮ LIỆU GỐC CSV (28,981 rows) │
                       └───────────────┬───────────────┘
                                       │
      ┌────────────────────────────────┼────────────────────────────────┐
      │ LỚP 1: Bootstrap Sampling      │ LỚP 1: Bootstrap Sampling      │ LỚP 1: Bootstrap Sampling
      │ (Lấy ngẫu nhiên ~63.2% hàng)   │ (Lấy ngẫu nhiên ~63.2% hàng)   │ (Lấy ngẫu nhiên ~63.2% hàng)
      ▼                                ▼                                ▼
┌───────────┐                    ┌───────────┐                    ┌───────────┐
│ Mẫu Hàng 1│                    │ Mẫu Hàng 2│                    │Mẫu Hàng150│
└─────┬─────┘                    └─────┬─────┘                    └─────┬─────┘
      │                                │                                │
      │ LỚP 2: Random Subspace         │ LỚP 2: Random Subspace         │ LỚP 2: Random Subspace
      │ (Chỉ chọn m = P/3 = 5 cột)     │ (Chỉ chọn m = P/3 = 5 cột)     │ (Chỉ chọn m = P/3 = 5 cột)
      ▼                                ▼                                ▼
┌───────────┐                    ┌───────────┐                    ┌───────────┐
│ Cây số 1  │                    │ Cây số 2  │                    │Cây số 150 │
└─────┬─────┘                    └─────┬─────┘                    └─────┬─────┘
      │                                │                                │
      └────────────────────────────────┼────────────────────────────────┘
                                       │ LỚP TỔNG HỢP: Average Voting
                                       ▼
                       $$\hat{y} = \frac{1}{150} \sum_{t=1}^{150} h_t(x)$$
                                       │
                                       ▼
                       [ ĐIỂM TƯƠNG QUAN DỰ BÁO CUỐI CÙNG ]
```

---

## 📌 TÓM TẮT DÀNH CHO BẠN (HỆ THỐNG THÔNG TIN)

1. **Số dự đoán Hồi quy**: Là con số thực `rec_rate` $\in [0.0, 1.0]$ đại diện cho xác suất người khiếm thị nghe tiếp bài ứng viên dựa trên dữ liệu lịch sử.
2. **Tác dụng của con số**: Dùng để so sánh và chấm điểm mức độ phù hợp giữa các chủ đề audio.
3. **Quy trình Ranking 4 tầng**: Phân tầng ứng viên $\rightarrow$ Chấm điểm bằng RF Regressor $\rightarrow$ Đa dạng hóa bằng Gumbel Sampling $\rightarrow$ Trả về JSON cho Mobile query Supabase.
