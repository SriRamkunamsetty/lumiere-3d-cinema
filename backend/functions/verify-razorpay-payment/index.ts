// Supabase Edge Function: verify-razorpay-payment
// Verifies Razorpay HMAC-SHA256 signature on the server and atomically confirms
// the booking + generates a signed QR ticket payload.
import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

async function hmacSha256Hex(secret: string, message: string): Promise<string> {
  const enc = new TextEncoder();
  const key = await crypto.subtle.importKey(
    "raw",
    enc.encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sig = await crypto.subtle.sign("HMAC", key, enc.encode(message));
  return Array.from(new Uint8Array(sig))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

function constantTimeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let mismatch = 0;
  for (let i = 0; i < a.length; i++) mismatch |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return mismatch === 0;
}

serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const rzpKeySecret = Deno.env.get("RAZORPAY_KEY_SECRET");
    const qrSecret = Deno.env.get("TICKET_QR_SIGNING_SECRET");

    if (!rzpKeySecret || !qrSecret) {
      return new Response(JSON.stringify({ error: "SERVER_SECRETS_NOT_CONFIGURED" }), {
        status: 503,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const authHeader = req.headers.get("Authorization") ?? "";
    const userClient = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authHeader } },
    });
    const { data: { user } } = await userClient.auth.getUser();
    if (!user) {
      return new Response(JSON.stringify({ error: "UNAUTHORIZED" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const { booking_id, razorpay_order_id, razorpay_payment_id, razorpay_signature } =
      await req.json();

    if (!booking_id || !razorpay_order_id || !razorpay_payment_id || !razorpay_signature) {
      return new Response(JSON.stringify({ error: "MISSING_PAYMENT_FIELDS" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const expected = await hmacSha256Hex(
      rzpKeySecret,
      `${razorpay_order_id}|${razorpay_payment_id}`,
    );

    const admin = createClient(supabaseUrl, serviceKey);

    // Ensure caller owns the booking
    const { data: booking } = await admin
      .from("bookings")
      .select("id, user_id, booking_code, show_id")
      .eq("id", booking_id)
      .single();

    if (!booking || booking.user_id !== user.id) {
      return new Response(JSON.stringify({ error: "BOOKING_NOT_FOUND" }), {
        status: 404,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    if (!constantTimeEqual(expected, razorpay_signature)) {
      await admin
        .from("payments")
        .update({ status: "failed", provider_payment_id: razorpay_payment_id })
        .eq("booking_id", booking_id)
        .eq("provider_order_id", razorpay_order_id);

      return new Response(JSON.stringify({ error: "INVALID_PAYMENT_SIGNATURE" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // Build signed QR payload for entry gate verification
    const rawPayload = JSON.stringify({
      v: 1,
      bid: booking.id,
      code: booking.booking_code,
      sid: booking.show_id,
      ts: Date.now(),
    });
    const qrSignature = await hmacSha256Hex(qrSecret, rawPayload);
    const qrPayload = btoa(JSON.stringify({ p: rawPayload, s: qrSignature }));

    const { data: confirmResult, error: cErr } = await admin.rpc(
      "confirm_booking_after_payment",
      {
        p_booking_id: booking_id,
        p_provider_order_id: razorpay_order_id,
        p_provider_payment_id: razorpay_payment_id,
        p_provider_signature: razorpay_signature,
        p_qr_payload: qrPayload,
        p_qr_signature: qrSignature,
      },
    );

    if (cErr) {
      return new Response(JSON.stringify({ error: cErr.message }), {
        status: 409,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    return new Response(JSON.stringify(confirmResult), {
      status: 200,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  } catch (err) {
    return new Response(JSON.stringify({ error: String(err) }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
