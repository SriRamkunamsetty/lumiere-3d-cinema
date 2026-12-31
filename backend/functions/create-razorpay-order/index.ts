// Supabase Edge Function: create-razorpay-order
// Creates an authoritative Razorpay Order for a pending booking owned by the caller.
import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const rzpKeyId = Deno.env.get("RAZORPAY_KEY_ID");
    const rzpKeySecret = Deno.env.get("RAZORPAY_KEY_SECRET");

    if (!rzpKeyId || !rzpKeySecret) {
      return new Response(
        JSON.stringify({ error: "RAZORPAY_NOT_CONFIGURED" }),
        { status: 503, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    const authHeader = req.headers.get("Authorization") ?? "";
    const userClient = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authHeader } },
    });
    const { data: { user }, error: userErr } = await userClient.auth.getUser();
    if (userErr || !user) {
      return new Response(JSON.stringify({ error: "UNAUTHORIZED" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const { booking_id } = await req.json();
    if (!booking_id) {
      return new Response(JSON.stringify({ error: "BOOKING_ID_REQUIRED" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const admin = createClient(supabaseUrl, serviceKey);
    const { data: booking, error: bErr } = await admin
      .from("bookings")
      .select("id, booking_code, user_id, total_paise, currency, status, expires_at")
      .eq("id", booking_id)
      .single();

    if (bErr || !booking || booking.user_id !== user.id) {
      return new Response(JSON.stringify({ error: "BOOKING_NOT_FOUND" }), {
        status: 404,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    if (booking.status !== "pending_payment" || new Date(booking.expires_at) < new Date()) {
      return new Response(JSON.stringify({ error: "BOOKING_EXPIRED_OR_INVALID" }), {
        status: 409,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const authBasic = btoa(`${rzpKeyId}:${rzpKeySecret}`);
    const orderRes = await fetch("https://api.razorpay.com/v1/orders", {
      method: "POST",
      headers: {
        Authorization: `Basic ${authBasic}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        amount: booking.total_paise,
        currency: booking.currency,
        receipt: booking.booking_code,
        notes: { booking_id: booking.id, user_id: user.id },
      }),
    });

    const orderJson = await orderRes.json();
    if (!orderRes.ok) {
      return new Response(
        JSON.stringify({ error: "RAZORPAY_ORDER_FAILED", details: orderJson }),
        { status: 502, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    await admin.from("payments").insert({
      booking_id: booking.id,
      user_id: user.id,
      provider: "razorpay",
      provider_order_id: orderJson.id,
      amount_paise: booking.total_paise,
      currency: booking.currency,
      status: "created",
    });

    return new Response(
      JSON.stringify({
        key_id: rzpKeyId,
        order_id: orderJson.id,
        amount_paise: booking.total_paise,
        currency: booking.currency,
        booking_code: booking.booking_code,
      }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  } catch (err) {
    return new Response(JSON.stringify({ error: String(err) }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
