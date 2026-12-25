// PSA: SePay webhook receiver. Keep all secrets in Supabase Edge Function secrets.
import { createClient } from "npm:@supabase/supabase-js@2";

const PAYMENT_CODE = /PSA[A-F0-9]{12}/i;

function parseEvent(body: Record<string, unknown>) {
  const content = String(body.content ?? body.description ?? "");
  const suppliedCode = String(body.code ?? "");
  const match = suppliedCode.match(PAYMENT_CODE) || content.toUpperCase().match(PAYMENT_CODE);
  return {
    code: match ? match[0].toUpperCase() : null,
    amount: Number(body.transferAmount ?? 0),
    eventId: Number(body.id ?? 0),
    transferType: String(body.transferType ?? "").toLowerCase()
  };
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return new Response("method_not_allowed", { status: 405 });

  // SePay API Key authentication: Authorization: Apikey <key>.
  // WEBHOOK_SECRET remains supported only for existing legacy setups.
  const expectedKey = Deno.env.get("SEPAY_WEBHOOK_API_KEY");
  const authorization = req.headers.get("authorization") ?? "";
  const legacySecret = Deno.env.get("WEBHOOK_SECRET");
  const legacyHeader = req.headers.get("x-webhook-secret") ?? "";
  const apiKeyValid = !!expectedKey && authorization === `Apikey ${expectedKey}`;
  const legacyValid = !!legacySecret && legacyHeader === legacySecret;
  if (!apiKeyValid && !legacyValid) {
    return Response.json({ success: false, error: "unauthorized" }, { status: 401 });
  }

  let body: Record<string, unknown>;
  try {
    body = await req.json();
  } catch {
    return Response.json({ success: false, error: "invalid_json" }, { status: 400 });
  }

  const event = parseEvent(body);
  if (event.transferType !== "in" || !event.code ||
      !Number.isSafeInteger(event.amount) || event.amount <= 0 ||
      !Number.isSafeInteger(event.eventId) || event.eventId <= 0) {
    return Response.json({ success: true, result: "ignored" });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !serviceRoleKey) {
    return Response.json({ success: false, error: "server_not_configured" }, { status: 500 });
  }

  const sb = createClient(supabaseUrl, serviceRoleKey);
  const { data, error } = await sb.rpc("credit_topup", {
    p_code: event.code,
    p_amount: event.amount,
    p_event_id: event.eventId
  });
  if (error) {
    console.error("credit_topup failed", error.message);
    return Response.json({ success: false, error: "credit_failed" }, { status: 500 });
  }

  return Response.json({ success: true, result: data });
});
