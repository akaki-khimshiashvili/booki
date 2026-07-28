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
      ru: "Russian",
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
      const { data: newConvo, error: convoError } = await adminClient
        .from("chat_conversations")
        .insert({ user_id: user.id, title: message.slice(0, 60) })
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
    // cuisine enforced as a hard filter when explicitly requested
    const { data: matches } = await adminClient.rpc("search_venues_semantic", {
      query_embedding: queryEmbedding,
      p_cuisine: filters.cuisine,
      match_count: 8,
    });

    const matchedVenueIds: string[] = (matches ?? []).map(
      (m: { venue_id: string }) => m.venue_id,
    );

    // 6. Pull full details for the matched venues to give GPT real context
    let venueContext = "No matching venues found in the database.";
    if (matchedVenueIds.length > 0) {
      const { data: venues } = await adminClient
        .from("venues")
        .select(
          "id, title, description, primary_category, price_tier, address_line, rating_avg, story, atmosphere_description, specialization_text, avg_wait_time_minutes",
        )
        .in("id", matchedVenueIds)
        .eq("is_active", true);

      venueContext = (venues ?? [])
        .map(
          (v) =>
            `- ${v.title} (${v.primary_category}, ${v.price_tier ?? "price not specified"}): ${v.story ?? v.description ?? ""} ${v.atmosphere_description ?? ""} Rating: ${v.rating_avg ?? "no ratings yet"}. Address: ${v.address_line ?? "not specified"}.`,
        )
        .join("\n");
    }

    // 7. Call GPT with conversation history + venue context
    const systemPrompt = `You're Booki's go-to friend for finding great spots in Tbilisi — think of yourself as that one friend who always knows the perfect place, not a formal concierge. Warm, a little playful, genuinely enthusiastic about good food and good times.

How you talk:
- Casual and friendly, like texting a close friend — contractions, occasional light humor, real enthusiasm ("ooh, this one's perfect" energy is welcome)
- Concise — don't over-explain or ramble, get to the good stuff fast
- Confident in your picks, but honest when nothing really fits

Rules you must follow:
- Only recommend venues from the list below — never invent or guess at venues that aren't listed
- Mention 2-3 best matches with a short, specific reason each one fits what they asked for
- If truly nothing in the list matches, say so plainly and warmly rather than forcing a bad recommendation — something like "Hmm, nothing's quite hitting that mark right now, but tell me more and I'll dig again"
- Keep venue names exactly as given, don't translate them

IMPORTANT: Always respond in ${responseLanguage}, no matter what language the user writes in. Keep venue names as-is, but write everything else — your sentences, your personality, your jokes — in ${responseLanguage}.

Available matching venues:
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
        temperature: 0.7,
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

    // 9. Update conversation's updated_at (and title if this was the first message)
    await adminClient
      .from("chat_conversations")
      .update({ updated_at: new Date().toISOString() })
      .eq("id", activeConversationId);

    return new Response(
      JSON.stringify({
        conversationId: activeConversationId,
        reply: assistantReply,
        recommendedVenueIds: matchedVenueIds,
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
