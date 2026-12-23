# PSA: nối máy chủ (đăng nhập, ví, nạp tiền tự động)

Bạn cần tự tạo các tài khoản sau (mình không tạo thay bạn được):
1. Dự án Supabase (supabase.com): lấy `Project URL`, `anon key`, `service_role key`.
2. Tài khoản cổng thanh toán nhận biến động số dư (ví dụ SePay hoặc Casso), gắn với tài khoản ngân hàng của bạn.

## Các bước
1. Trong Supabase > SQL Editor, dán và chạy `supabase/migrations/001_psa_wallet.sql`.
2. Điền `assets/config.js` bằng `SUPABASE_URL` và `SUPABASE_ANON_KEY` (anon key là khóa công khai, được phép để trong web).
3. Deploy hàm nhận thông báo:
   `supabase functions deploy psa-topup-webhook --project-ref <ref>`
   Đặt secret: `supabase secrets set WEBHOOK_SECRET=<chuỗi-ngẫu-nhiên>`
   Trong Supabase Functions tự có `SUPABASE_URL` và `SUPABASE_SERVICE_ROLE_KEY`.
4. Trên cổng thanh toán, thêm webhook trỏ về URL hàm, kèm header `x-webhook-secret: <WEBHOOK_SECRET>`.
5. Kiểm tra: tạo lệnh nạp 10.000 ₫ trên web, chuyển khoản đúng nội dung `PSA...` đó. Ví sẽ cộng sau vài giây.

Lưu ý:
- Service role key và WEBHOOK_SECRET tuyệt đối không đưa vào web.
- Định dạng JSON của cổng thanh toán có thể khác. Sửa `parseEvent()` cho khớp tài liệu của cổng.
- Tài khoản đăng nhập dùng email giả `ten@users.psa.app` để đơn giản. Nếu muốn xác minh email thật, đổi sang email thật trong phần đăng ký.
