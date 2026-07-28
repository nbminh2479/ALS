# HƯỚNG DẪN CHI TIẾT THUẬT TOÁN RANDOM FOREST & HỆ THỐNG GỢI Ý AUDIO 

**Dành cho:** Chuyên viên / Sinh viên ngành **Hệ thống thông tin (Information Systems)**  
**Tác giả:** Giảng viên Hướng dẫn AI & Hệ thống Đề xuất (Recommendation Systems)

---

## 👨‍🏫 LỜI MỞ ĐẦU TỪ GIẢNG VIÊN

Chào bạn! Trong phiên bản cập nhật này, thầy đã bổ sung thêm **các thuật ngữ Khoa học máy tính chuyên sâu (Computer Science / Machine Learning)** kèm theo **sơ đồ & minh họa đường chạy thuật toán (Algorithmic Diagrams)**.

Việc nắm bắt các thuật ngữ này sẽ giúp bạn dễ dàng làm việc với các Kỹ sư Khoa học dữ liệu (Data Scientist) và Kỹ sư AI khi thiết kế kiến trúc Hệ thống thông tin cho doanh nghiệp.

---

## 📚 1. TỪ ĐIỂN THUẬT NGỮ KHOA HỌC MÁY TÍNH CỐT LÕI (CS / ML DICTIONARY)

| Thuật Ngữ CS/ML | Khái Niệm Khoa Học | Giải Thích Trực Quan Cho Dân HTTT |
| :--- | :--- | :--- |
| **Overfitting** | Hiện tượng mô hình quá khớp dữ liệu huấn luyện (Training data), mất khả năng tổng quát hóa (Generalization). | **"Học vẹt"**: Giống như sinh viên học thuộc lòng từng câu từng chữ đề thi cũ, nhưng khi gặp đề thi thật với số liệu mới thì làm sai hoàn toàn. |
| **Underfitting** | Mô hình quá đơn giản, chưa học đủ cấu trúc ẩn của dữ liệu. | **"Học sơ sài"**: Sinh viên chỉ đọc lướt bìa sách, vào phòng thi không biết làm bài. |
| **Ensemble Learning** | Phương pháp kết hợp nhiều mô hình yếu (Weak Learners) thành mô hình mạnh (Strong Learner). | **"Trí tuệ tập thể"**: Hỏi ý kiến của 100 chuyên gia rồi lấy số đông, tốt hơn nghe theo 1 người. |
| **Bagging (Bootstrap Aggregating)** | Kỹ thuật chia dữ liệu thành nhiều tập con ngẫu nhiên có hoàn lại để huấn luyện các mô hình song song. | **"Chia nhỏ tài liệu"**: Giao cho 100 sinh viên, mỗi người đọc ngẫu nhiên một vài chương sách khác nhau rồi tổng hợp lại. |
| **Feature Importance** | Chỉ số đo lường mức độ đóng góp của từng biến đầu vào đối với quyết định của mô hình. | **"Trọng số ảnh hưởng"**: Xác định xem yếu tố nào quyết định việc nghe tiếp (ví dụ: Tần suất tạm dừng quan trọng hơn Thời lượng bài). |
| **Hyperparameters** | Các thông số cấu hình do người lập trình ấn định trước khi huấn luyện mô hình. | **"Nút vặn cấu hình hệ thống"**: Số lượng cây (`n_estimators`), độ sâu tối đa của cây (`max_depth`). |
| **Gumbel-Softmax Perturbation** | Kỹ thuật thêm nhiễu ngẫu nhiên phân bố Gumbel vào điểm số dự báo để tạo tính đa dạng. | **"Xoay xở linh hoạt"**: Giúp danh sách hiển thị tự động biến đổi vị trí mà không làm mất đi các bài nghe tốt nhất. |
| **MMR (Maximal Marginal Relevance)** | Thuật toán tối ưu đa mục tiêu: vừa tối đa hóa độ liên quan vừa tối đa hóa độ đa dạng cận biên. | **"Tránh trùng lặp chủ đề"**: Không giới thiệu 5 bài liên tiếp cùng 1 chủ đề hẹp. |
| **NDCG@K (Normalized Discounted Cumulative Gain)** | Độ đo đánh giá chất lượng xếp hạng có tính đến vị trí của bài nghe trong Top K. | **"Chỉ số hài lòng xếp hạng"**: Bài hay nằm ở vị trí #1 được điểm cao hơn bài hay nằm ở vị trí #5. |

---

## 📉 MINH HỌA 1: BẢN CHẤT CỦA OVERFITTING VS UNDERFITTING

Hãy nhìn vào đường ranh giới quyết định (Decision Boundary) dưới đây:

```
    [UNDERFITTING]                   [OPTIMAL (RANDOM FOREST)]                [OVERFITTING]
 (Đường thẳng quá đơn giản)         (Đường cong mềm mại, chuẩn xác)        (Đường ngoằn ngoèo học vẹt)

      O   O   │  X                   O   O  ╭───╮  X                     O   O ┌───┐ X   
    O   O     │    X               O   O    │   │    X                 O   O   │ O │   X 
   ───────────┼───────            ──────────┼───┴───────              ─────┐ │ └─┼─────
      O   O   │  X   X               O   O  │   X   X                  O   │ O │ X   X 
        O     │    X                   O    ╰─────── X                   O └───┘   X   
 (Sai số cao cả Train & Test)        (Học chuẩn, Test chính xác)       (Train 100% đúng, Test sai bét)
```

---

## 🌳 2. CÂY QUYẾT ĐỊNH (DECISION TREE) CHẠY NHƯ THẾ NÀO?

### 🛣️ Đường Minh Họa Cách 1 Cây Quyết Định Rẽ Nhánh (Decision Flow):

Giả sử hệ thống đang xét bài học: *"Bài 15: Sử dụng điện thoại thông minh"*. Cây quyết định sẽ đi qua các nút kiểm tra (Split Nodes):

```
                       [ BẮT ĐẦU: XÉT BÀI 15 ]
                                  │
                 Is Same Parent Group? (Cùng nhóm cha?)
                                 / \
                         Có /       \ Không
                           /         \
   [ source_avg_pause_count > 2.5? ]   [ parent_distance <= 2? ]
            /           \                      /          \
    Có /                 \ Không       Có /                \ Không
      /                   \              /                  \
(Score = 0.92)      (Score = 0.75)   (Score = 0.60)     (Score = 0.25)
 [Gợi ý rất cao]     [Gợi ý khá]      [Gợi ý vừa]        [Không gợi ý]
```

> **Tại sao Random Forest lại giải quyết được Overfitting?**  
> Nếu 1 cây tự đưa ra quy trình trên, nó có thể bị sai. Nhưng Random Forest xây dựng **150 cây khác nhau**, mỗi cây nhìn một nhóm nút rẽ nhánh ngẫu nhiên, sau đó lấy **trung bình cộng điểm của 150 cây**:
> $$\text{Score}_{Final} = \frac{\text{Score}_{\text{Cây 1}} + \text{Score}_{\text{Cây 2}} + ... + \text{Score}_{\text{Cây 150}}}{150}$$

---

## 🔄 3. BAGGING & BOOTSTRAP AGGREGATING TRONG RANDOM FOREST

Dưới đây là minh họa đường chạy của quy trình **Bagging** tạo ra 150 cây từ dữ liệu CSV ban đầu:

```
                       ┌───────────────────────────────┐
                       │ DỮ LIỆU GỐC CSV (28,981 rows) │
                       └───────────────┬───────────────┘
                                       │
      ┌────────────────────────────────┼────────────────────────────────┐
      │ (Bootstrap Sample 1)           │ (Bootstrap Sample 2)           │ (Bootstrap Sample 150)
      ▼                                ▼                                ▼
┌───────────┐                    ┌───────────┐                    ┌───────────┐
│ Sample #1 │                    │ Sample #2 │                    │Sample #150│
└─────┬─────┘                    └─────┬─────┘                    └─────┬─────┘
      │                                │                                │
      ▼                                ▼                                ▼
┌───────────┐                    ┌───────────┐                    ┌───────────┐
│  Cây #1   │                    │  Cây #2   │                    │ Cây #150  │
└─────┬─────┘                    └─────┬─────┘                    └─────┬─────┘
      │                                │                                │
      └────────────────────────────────┼────────────────────────────────┘
                                       │ (Dự đoán song song / Parallel)
                                       ▼
                     ┌──────────────────────────────────┐
                     │ LẤY TRUNG BÌNH CỘNG (AGGREGATING) │
                     └─────────────────┬────────────────┘
                                       │
                                       ▼
                        [ ĐIỂM SỐ DỰ BÁO CUỐI CÙNG ]
```

---

## 🎲 4. ĐƯỜNG MINH HỌA THUẬT TOÁN GUMBEL-TOP-K SAMPLING (XÓA TRÙNG LẶP)

Để giải quyết vấn đề **"Cùng 1 đầu vào trả về kết quả y chang nhau"**, chúng ta đã can thiệp vào tầng suy luận sau mô hình ML:

```
[ ĐIỂM CỐ ĐỊNH TỪ RANDOM FOREST ]
Bài A: 0.95
Bài B: 0.90
Bài C: 0.88
Bài D: 0.85
Bài E: 0.80
      │
      ▼
[ CỘNG NHIỄU GUMBEL STOCHASTIC JITTER ] 
S_perturbed = Score + Temp * (-log(-log(Uniform(0,1))))
      │
      ├───────────────────────────────┬───────────────────────────────┐
      ▼                               ▼                               ▼
 [ LẦN GỌI 1 ]                   [ LẦN GỌI 2 ]                   [ LẦN GỌI 3 ]
 Bài A: 0.95 + 0.02 = 0.97 (1)   Bài A: 0.95 - 0.08 = 0.87 (3)   Bài C: 0.88 + 0.11 = 0.99 (1)
 Bài B: 0.90 + 0.05 = 0.95 (2)   Bài B: 0.90 + 0.06 = 0.96 (1)   Bài A: 0.95 + 0.01 = 0.96 (2)
 Bài C: 0.88 + 0.01 = 0.89 (3)   Bài C: 0.88 + 0.03 = 0.91 (2)   Bài B: 0.90 + 0.02 = 0.92 (3)
 Bài D: 0.85 + 0.03 = 0.88 (4)   Bài E: 0.80 + 0.09 = 0.89 (4)   Bài D: 0.85 + 0.05 = 0.90 (4)
      │                               │                               │
      ▼                               ▼                               ▼
Danh sách: [A, B, C, D]         Danh sách: [B, C, A, E]         Danh sách: [C, A, B, D]
 (MỚI MẼ, ĐA DẠNG)                (KHÔNG TRÙNG LẶP)                (VẪN ĐÚNG CHỦ ĐỀ)
```

---

## ⚖️ 5. THUẬT TOÁN MMR (MAXIMAL MARGINAL RELEVANCE) CHẠY NHƯ THẾ NÀO?

Hàm mục tiêu của thuật toán MMR giúp cân bằng véc-tơ Độ liên quan và Véc-tơ Phạt trùng lặp chủ đề:

$$\text{MMR} = \arg\max_{D_i \in R \setminus S} \left[ \lambda \cdot \text{Sim}_1(D_i, Q) - (1 - \lambda) \max_{D_j \in S} \text{Sim}_2(D_i, D_j) \right]$$

### 📉 Sơ Đồ Không Gian Véc-Tơ MMR:

```
                            [ Chủ Đề Bài Đang Nghe (Q) ]
                                         │
                    ┌────────────────────┴────────────────────┐
                    │ Độ liên quan cao (Sim 1)                │
                    ▼                                         ▼
         [ Bài A: Giặt áo ]                       [ Bài B: Phơi quần ]
         (Parent Topic: 1)                        (Parent Topic: 1)
                    │                                         │
                    └────────────────────┬────────────────────┘
                                         │  ⚠️ Xung đột trùng nhóm! (Sim 2 cao)
                                         ▼
                        [ THUẬT TOÁN MMR PHẠT ĐỂM BÀI B ]
                                         │
                                         ▼
                      [ ĐƯA BÀI C: Nấu ăn (Parent Topic: 4) LÊN TOP 2 ]
```

---

## 📌 TÓM TẮT DÀNH CHO BẠN (HỆ THỐNG THÔNG TIN)

1. **Overfitting**: Là hiện tượng mô hình "học vẹt". Random Forest dùng kỹ thuật **Bagging (150 cây)** để triệt tiêu hoàn toàn Overfitting.
2. **Feature Importance**: Giúp kiến trúc sư Hệ thống thông tin biết biến nào có giá trị nhất trong cơ sở dữ liệu.
3. **Gumbel-Top-k Sampling & MMR**: Là 2 thuật toán toán học được cải tiến ở tầng suy luận, giúp giải quyết triệt để lỗi "cùng 1 đầu vào ra kết quả y chang nhau" mà vẫn giữ nguyên 100% độ chính xác của Random Forest.
