# PSA Admin – cài đặt backend

## Phạm vi
Trang quản trị sử dụng schema PSA đang tồn tại. Migration `002_psa_admin_backend.sql` chỉ bổ sung bảng `user_presence` và RPC `psa_admin_dashboard_stats()`; không tạo lại `profiles`, `orders`, `topups` hay thêm cột `profiles.role`.

## Cài đặt
1. Xác nhận `assets/config.js` trỏ đúng Supabase project PSA.
2. Migration bổ sung bảng presence và RPC thống kê. Bản migration tương thích này đã được áp dụng trên project Supabase PSA.
3. Quyền truy cập dashboard được kiểm tra bằng hàm `public.is_admin()` hiện có. Tài khoản quản trị phải khớp UUID được cấu hình tin cậy trong hàm này.
4. Đăng nhập bằng tài khoản được cấp quyền, sau đó mở mục Quản trị.

## Bảo mật và giới hạn
- RPC thống kê chỉ cấp EXECUTE cho role `authenticated` và tự xác minh qua `public.is_admin()`.
- Không đưa `service_role` key vào HTML, `assets/config.js` hoặc GitHub.
- Heartbeat presence chỉ cho phép người dùng ghi/cập nhật dòng của chính họ.
- Doanh thu hiện cộng `orders.amount` với trạng thái `paid` hoặc `delivered`, theo schema PSA hiện tại.
- Dashboard cung cấp số liệu tổng hợp. Các luồng CRUD quản lý sản phẩm, đơn hàng, người dùng, rút tiền và thanh toán chưa hoàn thiện chỉ bằng thay đổi này; cần triển khai và kiểm thử riêng trước khi vận hành.
