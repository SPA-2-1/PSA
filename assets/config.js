// Cấu hình Supabase. Khóa publishable dùng được trong web.
// KHÔNG đưa service_role key vào file này.
window.PSA_CONFIG = {
  SUPABASE_URL: "https://egkvdhjgoadkelldhwpa.supabase.co",
  SUPABASE_ANON_KEY: "sb_publishable_V_E2ZswsVGezddvfUtfA0g_Ub0WSb1p",
  PAYMENT: {
    BANK_ID: "",       // Mã ngân hàng VietQR, ví dụ BIN hoặc mã ngân hàng được VietQR hỗ trợ
    BANK_NAME: "",     // Tên ngân hàng hiển thị
    ACCOUNT_NO: "",    // Số tài khoản nhận tiền của bạn
    ACCOUNT_NAME: ""   // Tên chủ tài khoản viết IN HOA không dấu
  }
};
