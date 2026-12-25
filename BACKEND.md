# PSA: Supabase Auth + ví + nạp tiền tự động SePay

## 1. Cấu hình Supabase
1. Tạo hoặc mở dự án Supabase.
2. Trong **Authentication → Providers → Email**, nếu tiếp tục dùng tên đăng nhập PSA (không nhập email thật), hãy tắt **Confirm email**. Ứng dụng hiện ánh xạ username thành email nội bộ `username@users.psa.app`; nếu muốn xác minh email thật, cần đổi biểu mẫu đăng ký sang thu thập email thật.
3. Chạy lần lượt các file trong **SQL Editor**:
   - `supabase/migrations/001_psa_wallet.sql`
   - `supabase/migrations/002_secure_sepay_topup.sql`
4. `assets/config.js` chứa Supabase Project URL và publishable/anon key. Đây là cấu hình công khai phía trình duyệt; tuyệt đối không thêm service-role key vào file này.

## 2. Cấu hình ngân hàng và QR VietQR
Trong `assets/config.js`, điền:
- `PAYMENT.BANK_ID`: mã BIN hoặc mã ngân hàng VietQR hỗ trợ.
- `PAYMENT.BANK_NAME`: tên ngân hàng hiển thị.
- `PAYMENT.ACCOUNT_NO`: số tài khoản nhận tiền.
- `PAYMENT.ACCOUNT_NAME`: tên chủ tài khoản IN HOA, không dấu.

QR chỉ được hiển thị khi đủ 3 trường BANK_ID, ACCOUNT_NO và ACCOUNT_NAME. Hãy kiểm tra kỹ tài khoản nhận trước khi đưa website vào sử dụng thật.

## 3. Deploy webhook SePay
1. Cài Supabase CLI và đăng nhập vào đúng dự án.
2. Deploy:
   ```sh
   supabase functions deploy psa-topup-webhook --project-ref <PROJECT_REF>
   ```
3. Tạo API Key webhook trong SePay, sau đó đặt secret trên Supabase:
   ```sh
   supabase secrets set SEPAY_WEBHOOK_API_KEY=<SEPAY_WEBHOOK_API_KEY> --project-ref <PROJECT_REF>
   ```
   Supabase Edge Function tự có `SUPABASE_URL` và `SUPABASE_SERVICE_ROLE_KEY`; không đưa hai giá trị này vào frontend.
4. Trong SePay Dashboard → Tích hợp → Webhooks:
   - URL: `https://<PROJECT_REF>.supabase.co/functions/v1/psa-topup-webhook`
   - Sự kiện: chỉ **Có tiền vào**.
   - Định dạng: JSON.
   - Xác thực: **API Key**, dùng đúng key đã lưu ở `SEPAY_WEBHOOK_API_KEY`.
   - Bật tự động gửi lại khi máy chủ trả lỗi.
5. Gửi thử webhook từ SePay và kiểm tra log của Edge Function.

## 4. Luồng xử lý và bảo mật
- Supabase Auth quản lý phiên đăng nhập và tài khoản.
- Lệnh nạp được tạo bằng RPC `create_topup`; trình duyệt không được tự ghi trạng thái đã thanh toán hoặc cộng số dư.
- Mỗi lệnh có mã `PSA` + 12 ký tự hex, QR điền sẵn số tiền và nội dung.
- Webhook chỉ xử lý giao dịch tiền vào, so khớp chính xác mã và số tiền.
- ID giao dịch SePay được lưu duy nhất; gửi webhook lặp lại không thể cộng tiền hai lần.
- Cộng số dư và đánh dấu lệnh nạp được thực hiện nguyên tử trong PostgreSQL.
- Service-role key và API key webhook chỉ được lưu trong Supabase Secrets.

## 5. Kiểm thử trước khi bật nhận tiền thật
1. Chạy cả hai migration.
2. Deploy Edge Function và đặt secret.
3. Điền thông tin tài khoản nhận tiền trong `assets/config.js`.
4. Tạo tài khoản PSA, đăng nhập, tạo lệnh nạp thử.
5. Dùng SePay Test mode để gửi giao dịch có đúng mã và số tiền; kiểm tra số dư và lịch sử.
6. Gửi lại cùng một webhook để xác nhận số dư không tăng lần hai.

Tài liệu SePay: https://docs.sepay.vn/tich-hop-webhooks.html
