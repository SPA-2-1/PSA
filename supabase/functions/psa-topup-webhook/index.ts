// PSA: nhận thông báo biến động số dư từ cổng thanh toán và cộng ví.
// Đặt biến môi trường: WEBHOOK_SECRET, SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY
// Điều chỉnh field trong parseEvent() cho đúng định dạng cổng bạn dùng (SePay/Casso/...).
import { createClient } from "npm:@supabase/supabase-js@2";

const CODE = /PSA[A-Z0-9]{1,8}\d{4}/;

function parseEvent(body: any): { code: string | null; amount: number } {
  const content: string = body?.content ?? body?.description ?? body?.data?.[0]?.description ?? "";
  const amount = Number(body?.transferAmount ?? body?.amount ?? body?.data?.[0]?.amount ?? 0);
  const m = String(content).toUpperCase().match(CODE);
  return { code: m ? m[0] : null, amount };
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return new Response("method", { status: 405 });
  const secret = Deno.env.get("WEBHOOK_SECRET");
  if (!secret || req.headers.get("x-webhook-secret") !== secret) {
    return new Response("unauthorized", { status: 401 });
  }
  const { code, amount } = parseEvent(await req.json());
  if (!code || amount <= 0) return Response.json({ ok: true, result: "ignored" });

  const sb = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
  const { data, error } = await sb.rpc("credit_topup", { p_code: code, p_amount: amount });
  if (error) return new Response(error.message, { status: 500 });
  return Response.json({ ok: true, result: data });
});
