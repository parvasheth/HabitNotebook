import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

async function sha256Hex(input: string): Promise<string> {
  const bytes = new TextEncoder().encode(input);
  const digest = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

function localDateKey(tz?: string): string {
  try {
    const fmt = new Intl.DateTimeFormat("en-CA", {
      timeZone: tz || "America/Los_Angeles",
      year: "numeric",
      month: "2-digit",
      day: "2-digit",
    });
    return fmt.format(new Date());
  } catch {
    return new Date().toISOString().slice(0, 10);
  }
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return new Response(JSON.stringify({ error: "Method not allowed" }), {
      status: 405,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  try {
    const authHeader = req.headers.get("Authorization") || "";
    const match = authHeader.match(/^Bearer\s+(.+)$/i);
    if (!match) {
      return new Response(JSON.stringify({ error: "Missing Bearer token" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const tokenHash = await sha256Hex(match[1].trim());
    const sb = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    );

    const { data: tokenRow, error: tokenErr } = await sb
      .from("shortcut_tokens")
      .select("id, user_id")
      .eq("token_hash", tokenHash)
      .maybeSingle();

    if (tokenErr || !tokenRow) {
      return new Response(JSON.stringify({ error: "Invalid token" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const body = await req.json();
    const habitQuery = String(body.habit || "").trim();
    const status = String(body.status || "done").toLowerCase();
    const date = body.date ? String(body.date).trim() : localDateKey(body.timezone);

    if (!habitQuery) {
      return new Response(JSON.stringify({ error: "Missing 'habit' field" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }
    if (!["done", "skip", "rest"].includes(status)) {
      return new Response(JSON.stringify({ error: "Invalid 'status' (use done, skip, or rest)" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }
    if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) {
      return new Response(JSON.stringify({ error: "Invalid 'date' (use YYYY-MM-DD)" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const { data: userHabits, error: habitsErr } = await sb
      .from("habits")
      .select("id, name, archived_at")
      .eq("user_id", tokenRow.user_id)
      .is("archived_at", null);

    if (habitsErr || !userHabits) {
      throw habitsErr || new Error("Failed to load habits");
    }

    const lowerQ = habitQuery.toLowerCase();
    const matched =
      userHabits.find((h) => h.id === habitQuery) ||
      userHabits.find((h) => h.name.toLowerCase() === lowerQ) ||
      userHabits.find((h) => h.name.toLowerCase().includes(lowerQ));

    if (!matched) {
      return new Response(JSON.stringify({ error: `Habit not found: ${habitQuery}` }), {
        status: 404,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const { error: upsertErr } = await sb.from("habit_entries").upsert(
      { habit_id: matched.id, date, status, done: status === "done" },
      { onConflict: "habit_id,date" },
    );

    if (upsertErr) throw upsertErr;

    await sb
      .from("shortcut_tokens")
      .update({ last_used_at: new Date().toISOString() })
      .eq("id", tokenRow.id);

    return new Response(
      JSON.stringify({ ok: true, habit: matched.name, habit_id: matched.id, date, status }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  } catch (err) {
    return new Response(JSON.stringify({ error: (err as Error).message || "Server error" }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
