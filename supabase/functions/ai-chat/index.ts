// supabase/functions/ai-chat/index.ts
import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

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

    // 4. Embed the user's message for semantic venue search
    const embeddingRes = await fetch("https://api.openai.com/v1/embeddings", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${openaiKey}`,
      },
      body: JSON.stringify({
        model: "text-embedding-3-small",
        input: message,
      }),
    });
    const embeddingData = await embeddingRes.json();
    const queryEmbedding = embeddingData.data[0].embedding;

    // 5. Hybrid search — semantic match against venue documents
    const { data: matches } = await adminClient.rpc("search_venues_semantic", {
      query_embedding: queryEmbedding,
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
    const systemPrompt = `You are Booki's friendly food and venue advisor for Tbilisi, Georgia. 
You help users find restaurants, cafes, and venues based on their needs (party size, budget, cuisine, location, atmosphere).
Only recommend venues from the list provided below — never invent venues that aren't listed.
Be warm, concise, and specific. Mention 2-3 best matches with a short reason why each fits their request.
If nothing in the list truly matches, say so honestly rather than forcing a recommendation.

IMPORTANT: Always respond in ${responseLanguage}, regardless of what language the user writes in. Keep venue names as they are (don't translate proper nouns), but write all your own sentences, explanations, and reasoning in ${responseLanguage}.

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
        model: "gpt-4o-mini",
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
