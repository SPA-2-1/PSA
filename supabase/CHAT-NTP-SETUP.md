# Kích hoạt trợ lý AI Chat NTP

Mã nguồn Chat NTP đã được thêm vào repository. Để bật trả lời bằng AI thật, cần triển khai Supabase Edge Function và đặt khóa OpenAI ở phía máy chủ.

## 1. Tạo OpenAI API key
- Mở https://platform.openai.com/api-keys
- Tạo API key riêng cho PSA.
- Không gửi key trong chat, không dán vào index.html hoặc GitHub source.

## 2. Lưu key trong Supabase
- Mở Supabase Dashboard của project `egkvdhjgoadkelldhwpa`.
- Vào **Edge Functions → Secrets**.
- Thêm secret:
  - Name: `OPENAI_API_KEY`
  - Value: API key vừa tạo
- Lưu lại. Không cần thêm SUPABASE_URL hoặc SUPABASE_PUBLISHABLE_KEYS; Supabase cung cấp các biến đó cho Edge Functions.

## 3. Cho phép GitHub triển khai function
- Tạo Supabase Personal Access Token tại https://supabase.com/dashboard/account/tokens
- Mở repository GitHub **SPA-2-1/PSA → Settings → Secrets and variables → Actions**.
- Chọn **New repository secret**.
- Name: `SUPABASE_ACCESS_TOKEN`
- Value: token vừa tạo.
- Không commit token vào mã nguồn.

## 4. Triển khai
Workflow `.github/workflows/deploy-chat-ntp.yml` sẽ tự triển khai function khi có thay đổi trong thư mục function. Có thể chạy thủ công tại GitHub → Actions → Deploy Chat NTP AI → Run workflow.

Function: `supabase/functions/psa-chat-ntp/index.ts`

## 5. Kiểm tra
- Mở PSA, đăng nhập tài khoản.
- Vào **Chat → Chat NTP** và gửi câu hỏi.
- Nếu báo máy chủ chưa cấu hình, kiểm tra secret `OPENAI_API_KEY` trong Supabase.
- Nếu báo chưa triển khai, mở GitHub Actions và xem log workflow.

## Chi phí
OpenAI API được tính phí riêng với gói ChatGPT. Chi phí phụ thuộc model và lượng token sử dụng; hãy đặt hạn mức chi tiêu trong API Platform trước khi mở cho khách hàng.
