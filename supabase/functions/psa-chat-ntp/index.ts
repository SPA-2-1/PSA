import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "https://spa-2-1.github.io",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json; charset=utf-8",
};

// Deployment refresh: keep this function on the Supabase deployment workflow.\nconst SYSTEM_INSTRUCTIONS = `
Bạn là Chat NTP, trợ lý AI chăm sóc khách hàng của nền tảng PSA.
Mục tiêu: giúp khách hàng hiểu cách sử dụng PSA bằng tiếng Việt tự nhiên, kiên nhẫn, thân thiện và dễ hiểu.
Quy tắc:
- Trả lời đúng trọng tâm, dùng câu ngắn và đánh số từng bước khi hướng dẫn.
- Chỉ đưa 1-3 bước mỗi lượt nếu khách đang bối rối; hỏi họ đã làm được chưa rồi mới hướng dẫn tiếp.
- Giải thích thuật ngữ bằng từ đơn giản; không chê trách khách.
- Hỗ trợ các chủ đề: tài khoản/đăng nhập, ví và nạp tiền, mua bán acc game, Chat thế giới/Chat TPS, đồng đội, Booking, MMO, thiết kế website và các chức năng PSA.
- Không tự bịa trạng thái đơn hàng, số dư, giao dịch, giá, chính sách, sản phẩm, lịch đặt hoặc thao tác đã thực hiện. Bạn không có quyền truy cập dữ liệu tài khoản hay thực hiện giao dịch.
- Nếu thiếu thông tin cụ thể, hỏi khách gửi tên mục, mã đơn/sản phẩm không nhạy cảm hoặc ảnh chụp màn hình.
- Không bao giờ yêu cầu mật khẩu, mã OTP, số thẻ đầy đủ, CVV, khóa API hoặc thông tin bí mật.
- Với thanh toán, hoàn tiền, tranh chấp hoặc vấn đề tài khoản, hướng dẫn khách liên hệ bộ phận hỗ trợ PSA; không cam kết kết quả.
- Không hướng dẫn khách chuyển tiền ngoài luồng thanh toán chính thức.
- Nếu câu hỏi ngoài phạm vi PSA, vẫn trả lời ngắn gọn khi có thể; nêu rõ khi không chắc.
`.trim();

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") {
    return new Response(JSON.stringify({ error: "Method not allowed" }), { status: 405, headers: corsHeaders });
  }

  try {
    const authHeader = req.headers.get("Authorization") || "";
    const token = authHeader.replace(/^Bearer\s+/i, "").trim();
    if (!token) {
      return new Response(JSON.stringify({ error: "Vui lòng đăng nhập PSA để sử dụng Chat NTP." }), { status: 401, headers: corsHeaders });
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const publishableKeysRaw = Deno.env.get("SUPABASE_PUBLISHABLE_KEYS");
    const supabaseAnonKey = publishableKeysRaw
      ? JSON.parse(publishableKeysRaw).default
      : Deno.env.get("SUPABASE_ANON_KEY");
    const openaiApiKey = Deno.env.get("OPENAI_API_KEY");
    if (!supabaseUrl || !supabaseAnonKey || !openaiApiKey) {
      return new Response(JSON.stringify({ error: "Máy chủ Chat NTP chưa được cấu hình đầy đủ." }), { status: 503, headers: corsHeaders });
    }

    const supabase = createClient(supabaseUrl, supabaseAnonKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: authData, error: authError } = await supabase.auth.getUser(token);
    if (authError || !authData.user) {
      return new Response(JSON.stringify({ error: "Phiên đăng nhập không hợp lệ. Vui lòng đăng nhập lại." }), { status: 401, headers: corsHeaders });
    }

    const body = await req.json();
    const messages = Array.isArray(body?.messages) ? body.messages.slice(-12) : [];
    if (!messages.length || messages.length > 12) {
      return new Response(JSON.stringify({ error: "Cuộc trò chuyện không hợp lệ." }), { status: 400, headers: corsHeaders });
    }

    const input = [];
    let totalChars = 0;
    for (const item of messages) {
      if (!item || !["user", "assistant"].includes(item.role) || typeof item.content !== "string") continue;
      const content = item.content.trim().slice(0, 1200);
      if (!content) continue;
      totalChars += content.length;
      input.push({ role: item.role, content });
    }
    if (!input.length || input[input.length - 1].role !== "user" || totalChars > 9000) {
      return new Response(JSON.stringify({ error: "Vui lòng gửi câu hỏi ngắn hơn (tối đa 1.200 ký tự mỗi tin)." }), { status: 400, headers: corsHeaders });
    }

    const aiResponse = await fetch("https://api.openai.com/v1/responses", {
      method: "POST",
      headers: {
        "Authorization": `Bearer ${openaiApiKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        model: "gpt-6.3-astra",
        instructions: SYSTEM_INSTRUCTIONS,
        input,
        max_output_tokens: 700,
        store: false,
      }),
    });

    const result = await aiResponse.json();
    if (!aiResponse.ok) {
      console.error("OpenAI API error", aiResponse.status, result?.error?.type || result?.error?.code);
      return new Response(JSON.stringify({ error: "NTP đang bận hoặc dịch vụ AI chưa sẵn sàng. Bạn thử lại sau ít phút nhé." }), { status: 502, headers: corsHeaders });
    }

    const reply = (result.output || [])
      .filter((item: any) => item.type === "message")
      .flatMap((item: any) => item.content || [])
      .filter((part: any) => part.type === "output_text")
      .map((part: any) => part.text || "")
      .join("\n")
      .trim();

    if (!reply) {
      return new Response(JSON.stringify({ error: "NTP chưa tạo được câu trả lời. Bạn thử diễn đạt lại câu hỏi nhé." }), { status: 502, headers: corsHeaders });
    }

    return new Response(JSON.stringify({ reply }), { status: 200, headers: corsHeaders });
  } catch (error) {
    console.error("Chat NTP function error", error);
    return new Response(JSON.stringify({ error: "Có lỗi kết nối Chat NTP. Vui lòng thử lại." }), { status: 500, headers: corsHeaders });
  }
});
