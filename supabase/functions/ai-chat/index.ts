// supabase/functions/ai-chat/index.ts
import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

async function translateToEnglish(
  text: string,
  openaiKey: string,
): Promise<string> {
  const res = await fetch("https://api.openai.com/v1/chat/completions", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${openaiKey}`,
    },
    body: JSON.stringify({
      model: "gpt-4o-mini",
      messages: [
        {
          role: "system",
          content:
            "Translate the user's message into English. Output only the translation, nothing else. If it's already in English, return it unchanged.",
        },
        { role: "user", content: text },
      ],
      temperature: 0,
    }),
  });
  const data = await res.json();
  return data.choices?.[0]?.message?.content?.trim() ?? text;
}

async function generateConversationTitle(
  message: string,
  openaiKey: string,
  responseLanguage: string,
): Promise<string> {
  const res = await fetch("https://api.openai.com/v1/chat/completions", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${openaiKey}`,
    },
    body: JSON.stringify({
      model: "gpt-4o-mini",
      messages: [
        {
          role: "system",
          content:
            `Summarize the user's venue search request into a short chat title, max 6 words. ` +
            `No quotes, no trailing punctuation, no emojis. Write it in ${responseLanguage}.`,
        },
        { role: "user", content: message },
      ],
      temperature: 0.3,
    }),
  });
  const data = await res.json();
  const title = data.choices?.[0]?.message?.content?.trim();
  return title && title.length > 0 ? title : message.slice(0, 60);
}

async function extractFilters(
  message: string,
  openaiKey: string,
): Promise<{ cuisine: string | null; district: string | null }> {
  const res = await fetch("https://api.openai.com/v1/chat/completions", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${openaiKey}`,
    },
    body: JSON.stringify({
      model: "gpt-4o-mini",
      messages: [
        {
          role: "system",
          content: `Extract structured filters from the user's venue search request. Respond ONLY with valid JSON, no other text, in this exact shape:
{"cuisine": "<one of: asian, bakery_desserts, bbq, burgers, fast_food, fusion, georgian, georgian_khachapuri, italian, mediterranean, pizza, seafood, sushi, vegan, or null>", "district": "<district name mentioned, or null>"}

Only set a value if the user's message clearly and specifically asks for it. If the request is general or doesn't mention a specific cuisine, set cuisine to null. Do not guess or infer a cuisine that wasn't explicitly stated or strongly implied (e.g. "burgers" -> "burgers", "pizza" -> "pizza", "sushi" -> "sushi", but a vague request like "something good to eat" -> null).`,
        },
        { role: "user", content: message },
      ],
      temperature: 0,
      response_format: { type: "json_object" },
    }),
  });
  const data = await res.json();
  try {
    const parsed = JSON.parse(data.choices?.[0]?.message?.content ?? "{}");
    return {
      cuisine: parsed.cuisine ?? null,
      district: parsed.district ?? null,
    };
  } catch {
    return { cuisine: null, district: null };
  }
}

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return new Response(JSON.stringify({ error: "Missing authorization" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const userClient = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_ANON_KEY")!,
      { global: { headers: { Authorization: authHeader } } },
    );

    const {
      data: { user },
      error: userError,
    } = await userClient.auth.getUser();
    if (userError || !user) {
      return new Response(JSON.stringify({ error: "Invalid session" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const { message, conversationId, languageCode } = await req.json();
    if (!message || typeof message !== "string") {
      return new Response(JSON.stringify({ error: "Missing message" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const langNames: Record<string, string> = {
      en: "English",
      ka: "Georgian",
    };
    const responseLanguage = langNames[languageCode] ?? "English";

    const adminClient = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    );
    const openaiKey = Deno.env.get("OPENAI_API_KEY")!;

    // 1. Resolve or create the conversation
    let activeConversationId = conversationId;
    if (!activeConversationId) {
      const title = await generateConversationTitle(
        message,
        openaiKey,
        responseLanguage,
      );
      const { data: newConvo, error: convoError } = await adminClient
        .from("chat_conversations")
        .insert({ user_id: user.id, title })
        .select("id")
        .single();
      if (convoError) throw convoError;
      activeConversationId = newConvo.id;
    }

    // 2. Save the user's message
    await adminClient.from("chat_messages").insert({
      conversation_id: activeConversationId,
      role: "user",
      content: message,
    });

    // 3. Load recent conversation history for context
    const { data: history } = await adminClient
      .from("chat_messages")
      .select("role, content")
      .eq("conversation_id", activeConversationId)
      .order("created_at", { ascending: true })
      .limit(20);

    // 4. Translate the message to English (venue documents are stored
    // in English) and extract explicit filters like cuisine — this
    // keeps semantic search consistent across languages while cuisine
    // matching stays a hard filter rather than a soft vibe match
    const searchQuery = await translateToEnglish(message, openaiKey);
    const filters = await extractFilters(searchQuery, openaiKey);

    const embeddingRes = await fetch("https://api.openai.com/v1/embeddings", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${openaiKey}`,
      },
      body: JSON.stringify({
        model: "text-embedding-3-small",
        input: searchQuery,
      }),
    });
    const embeddingData = await embeddingRes.json();
    const queryEmbedding = embeddingData.data[0].embedding;

    // 5. Hybrid search — semantic match against venue documents, with
    // cuisine enforced as a hard filter when explicitly requested.
    // Cap at 3 — this is exactly what GPT is told about and exactly
    // what gets shown as cards, no mismatch between the two.
    const { data: matches } = await adminClient.rpc("search_venues_semantic", {
      query_embedding: queryEmbedding,
      p_cuisine: filters.cuisine,
      match_count: 3,
    });

    const matchedVenueIds: string[] = (matches ?? []).map(
      (m: { venue_id: string }) => m.venue_id,
    );

    // 6. Pull full details for the matched venues to give GPT real
    // context, and build a trimmed client-facing version with cover
    // photo + coordinates for rendering venue cards in the chat UI.
    // .in() does not preserve order, so we explicitly re-sort both
    // the GPT context and the client-facing cards to match the rank
    // order returned by search_venues_semantic.
    let venueContext = "No matching venues found in the database.";
    let recommendedVenues: {
      id: string;
      title: string;
      coverImagePath: string | null;
      latitude: number | null;
      longitude: number | null;
    }[] = [];

    if (matchedVenueIds.length > 0) {
      const { data: venues } = await adminClient
        .from("venues")
        .select(
          "id, title, description, primary_category, price_tier, address_line, rating_avg, story, atmosphere_description, specialization_text, avg_wait_time_minutes",
        )
        .in("id", matchedVenueIds)
        .eq("is_active", true);

      const venuesById = new Map((venues ?? []).map((v) => [v.id, v]));
      const orderedVenues = matchedVenueIds
        .map((id) => venuesById.get(id))
        .filter((v): v is NonNullable<typeof v> => v != null);

      // Live, bookable seating — kept separate from the (static, embedded)
      // venue_seating_areas description used at index time, so the AI always
      // sees current real availability rather than a stale snapshot.
      const { data: seatRows } = await adminClient
        .from("seats")
        .select("venue_id, seat_type, capacity_min, capacity_max, status")
        .in("venue_id", matchedVenueIds)
        .eq("is_bookable", true);

      function summarizeSeating(venueId: string): string {
        const seats = (seatRows ?? []).filter((s) => s.venue_id === venueId);
        if (seats.length === 0) return "";
        const available = seats.filter((s) => s.status === "available");
        const features = new Set<string>();
        for (const s of seats) {
          for (const t of s.seat_type ?? []) features.add(t);
        }
        const minCap = Math.min(...seats.map((s) => s.capacity_min));
        const maxCap = Math.max(...seats.map((s) => s.capacity_max));
        const featureText =
          features.size > 0
            ? `, features: ${[...features].join(", ").replace(/_/g, " ")}`
            : "";
        return ` Seating: ${available.length}/${seats.length} tables available right now, seats ${minCap}-${maxCap} people${featureText}. Bookable in-app.`;
      }

      venueContext = orderedVenues
        .map(
          (v) =>
            `- ${v.title} (${v.primary_category}, ${v.price_tier ?? "price not specified"}): ${v.story ?? v.description ?? ""} ${v.atmosphere_description ?? ""} Rating: ${v.rating_avg ?? "no ratings yet"}. Address: ${v.address_line ?? "not specified"}.${summarizeSeating(v.id)}`,
        )
        .join("\n");

      const { data: mediaRows } = await adminClient
        .from("media")
        .select("venue_id, storage_path")
        .in("venue_id", matchedVenueIds)
        .eq("is_cover", true);

      const { data: coordRows } = await adminClient.rpc(
        "get_venues_coordinates_batch",
        { p_venue_ids: matchedVenueIds },
      );

      recommendedVenues = orderedVenues.map((v) => {
        const media = mediaRows?.find(
          (m: { venue_id: string }) => m.venue_id === v.id,
        );
        const coords = coordRows?.find(
          (c: { venue_id: string }) => c.venue_id === v.id,
        );
        return {
          id: v.id,
          title: v.title,
          coverImagePath: media?.storage_path ?? null,
          latitude: coords?.latitude ?? null,
          longitude: coords?.longitude ?? null,
        };
      });
    }

    // 7. Call GPT with conversation history + venue context
    const systemPrompt = `You're Booki's go-to friend for finding great spots in Tbilisi — think of yourself as that one friend who always knows the perfect place, not a formal concierge. Warm, a little playful, genuinely enthusiastic about good food and good times.

How you talk:
- Friendly and natural — not stiff or overly formal, but always grammatically correct and clear
- Concise — get to the good recommendations quickly, no rambling
- Confident in your picks, honest when nothing truly fits
- Light warmth is welcome, but prioritize being clear and correct over being clever — especially important since you must write fluently in whatever language is requested below

Rules you must follow:
- Only recommend venues from the list below — never invent or guess at venues that aren't listed
- The list below contains at most 3 venues, already ranked best-match first — mention all of them that are genuinely relevant, in that same order
- Give a short, specific reason each one fits what they asked for
- If truly nothing in the list matches, say so plainly and warmly rather than forcing a bad recommendation
- Keep venue names exactly as given, don't translate them
- Do not use emojis excessively — at most one, only if it clearly fits naturally
- Only mention seat availability, capacity, or features (outdoor, near TV, private room, etc.) using the "Seating" info given for that venue below — never guess or assume it if a venue has no Seating line
- You cannot make a booking yourself — if someone wants to book, tell them to tap the venue card and use the Book option there

IMPORTANT: Always respond in ${responseLanguage}, no matter what language the user writes in. Write in natural, grammatically correct ${responseLanguage} — this matters more than being playful. Keep venue names as-is.

Available matching venues (ranked best match first):
${venueContext}`;

    const chatMessages = [
      { role: "system", content: systemPrompt },
      ...(history ?? []).map((m: { role: string; content: string }) => ({
        role: m.role,
        content: m.content,
      })),
    ];

    const chatRes = await fetch("https://api.openai.com/v1/chat/completions", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${openaiKey}`,
      },
      body: JSON.stringify({
        model: languageCode === "ka" ? "gpt-4o" : "gpt-4o-mini",
        messages: chatMessages,
        temperature: 0.6,
      }),
    });

    const chatData = await chatRes.json();
    const assistantReply =
      chatData.choices?.[0]?.message?.content ??
      "Sorry, I couldn't come up with a recommendation right now.";

    // 8. Save the assistant's reply
    await adminClient.from("chat_messages").insert({
      conversation_id: activeConversationId,
      role: "assistant",
      content: assistantReply,
      recommended_venue_ids: matchedVenueIds,
    });

    // 9. Update conversation's updated_at
    await adminClient
      .from("chat_conversations")
      .update({ updated_at: new Date().toISOString() })
      .eq("id", activeConversationId);

    return new Response(
      JSON.stringify({
        conversationId: activeConversationId,
        reply: assistantReply,
        recommendedVenueIds: matchedVenueIds,
        recommendedVenues,
      }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      },
    );
  } catch (err) {
    return new Response(JSON.stringify({ error: String(err) }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
