Nghiên cứu thư mục D:\ALS\website của tôi ở phần admin trang reports báo cáo vi phạm, tích hợp AI vào hệ thống giúp xử lý vi phạm, cụ thể như sau

tận dụng ai API Key để xử lý vi phạm khi bình luận được tố cáo, bằng cách gửi bình luận về llm để xử lý và trả về json theo format sau:
Result:
{

Comment: nội dung bình luận

**Assess**: Mức độ nghiêm trọng

Resson: Lý do vi phạm chỉ ra có hay không

Score: thanh điểm nghiêm trọng tối đa 10 dựa theo quy tắc ứng xử bên dưới

}

Quy tắc ứng xử:

1. Không xúc phạm danh dự nhân phẩm người khác, vì đây là trang audio cho người khiếm thị các từ ngữ xúc phạm thị giác đều bị cấm
2. không xúc phạm tự do tôn giáo
3. không xúc phạm nhà nước
4. không đăng nội dung phản động gây chia rẽ dân tộc
5. Không đăng nội dung tình dục, quấy rối tình dục
6. không xúc phạm trẻ em, ấu dâm
7. không xúc phạm phụ nữ

Tùy theo score đánh giá nếu = 0 thì không bị gì nếu từ 7 điểm trở lên sẽ xóa bình kèm khóa tài khoản 3 ngày, lần sau 7 ngày, lần cuối vĩnh viễn, kèm thông báo đến người dùng qua email mỗi lần, còn nếu dưới 7 sẽ tùy mức độ nhẹ sẽ xóa bình luận và hiện thông báo cảnh cáo, lần 2 khóa chức năng bình luận, lần 3 khóa tài khoản 7 ngày, còn tái phạm nữa khóa tài khoản vĩnh viễn. áp dụng cho cả tài khoản người dùng và chủ kênh audio

ở trang reports chức năng này admin có thể bật tắt tùy ý và tùy chọn nâng cao cho quyền AI tự động thực thi xử phạm.

*Mô tả cấu trúc database superbase nằm ở file D:\ALS\website\database-schema.md
