# PSA Admin – cài đặt backend

## Phạm vi
Migration này tạo dữ liệu quản trị cho sản phẩm, đơn hàng, chi tiết đơn, yêu cầu rút tiền, sự kiện, thông báo, game/dịch vụ và trạng thái online. RLS giới hạn dữ liệu khách hàng; thao tác quản trị yêu cầu `profiles.role = 'admin' (liên kết qua `profiles.auth_user_id`)`. Dashboard gọi RPC `psa_admin_dashboard_stats()` để lấy số liệu thật.

## Cài đặt
1. Đảm bảo dự án Supabase đang dùng đúng Project URL trong `assets/config.js`.
2. Supabase Dashboard → SQL Editor → New query.
3. Chạy `supabase/migrations/002_psa_admin_backend.sql` sau migration ví `001_psa_wallet.sql`.
4. Tạo một tài khoản PSA qua trang đăng ký và đăng nhập ít nhất một lần để trigger tạo dòng `profiles`.
5. Supabase → Authentication → Users, sao chép UUID của tài khoản quản trị đó.
6. Trong SQL Editor, chạy câu lệnh sau với UUID thật:
   ```sql
   update public.profiles
   set role = 'admin'
   where auth_user_id = 'THAY-BANG-AUTH-USER-UUID';
   ```
7. Đăng xuất rồi đăng nhập lại trên web, mở mục Quản trị.

## Bảo mật
- Không thêm nút tự cấp quyền admin ở frontend.
- Không đưa `service_role` key vào `assets/config.js`, HTML hoặc GitHub.
- Chỉ cấp role admin cho tài khoản do chủ website kiểm soát.
- Số liệu online dựa trên heartbeat mỗi phút và phiên hoạt động trong 5 phút gần nhất.
- Doanh thu tính từ đơn có trạng thái `confirmed`, `processing`, hoặc `completed`. Điều chỉnh quy tắc nếu nghiệp vụ PSA khác.

## Trạng thái hiện tại
- Đã có schema, RLS, RPC thống kê và kiểm tra role ở trang admin.
- Các màn CRUD chi tiết (biểu mẫu thêm/sửa sản phẩm, duyệt đơn, xử lý rút tiền, tạo sự kiện và gửi thông báo) chưa được nối vào nút thao tác. Cần triển khai và kiểm thử từng luồng trước khi vận hành thật.
- Bảng `orders` mới là nền dữ liệu. Không tự động ghi nhận doanh thu cho đến khi luồng thanh toán/đơn hàng cập nhật trạng thái an toàn từ backend.
