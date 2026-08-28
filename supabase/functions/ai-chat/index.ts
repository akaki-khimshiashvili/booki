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
            "Translate the user's message into English. Output only the translation, nothing else. If it's already in English, return it unchanged. " +
            "If a word or phrase is (or plausibly could be) the proper name of a restaurant, bar, or venue — even one built out of ordinary words that also have a literal meaning (e.g. a Georgian venue named \"Puri Guliani\", literally \"heartfelt bread\") — keep that name exactly as written, in its original script and word order, rather than translating it literally. This applies even when the diner's spelling drops case endings or adds one for grammar (e.g. a Georgian locative like \"...-shi\" glued onto the end, meaning \"at/in ...\") — strip only that grammatical ending, never the name itself.",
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

const VALID_SEAT_TYPES = [
  "outdoor",
  "window",
  "tv",
  "private_room",
  "bar_counter",
  "standard",
];

// Takes the tail of the conversation (not just the latest message) so a
// short follow-up like "4, outdoor please" is understood as continuing a
// booking the assistant just asked clarifying questions about — reading
// only the newest message in isolation, that reply looks like nothing at
// all (no "book" verb, no venue), and the flow would never progress past
// its own clarifying question.
async function extractBookingIntent(
  recentTurns: { role: string; content: string }[],
  openaiKey: string,
): Promise<{
  wantsToBook: boolean;
  venueName: string | null;
  partySize: number | null;
  seatPreference: string | null;
}> {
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
          content: `You're reading the tail end of a diner's chat with a restaurant-booking assistant, ending with their latest message. Extract table-booking intent and details from it. Respond ONLY with valid JSON, no other text, in this exact shape:
{"wantsToBook": <true or false>, "venueName": "<venue name explicitly mentioned in the LATEST message, or null>", "partySize": <number of people for the reservation, or null>, "seatPreference": "<one of outdoor, window, tv, private_room, bar_counter, standard, or null>"}

wantsToBook is true ONLY when the diner is clearly and directly asking to book/reserve/hold a table or seat right now (e.g. "book it", "reserve a table for 4", "book me a table", "find me an available seat"), OR when their latest message is answering a clarifying question the assistant just asked to complete an ALREADY-REQUESTED booking (e.g. the assistant asked "how many people, and any seating preference?" and the diner replies "4, outdoor please" or just "4"), OR when the assistant's own previous message proactively offered to check for / book an available seat at a specific venue (e.g. "want me to see if there's a free table there for you?") and the diner's latest message is a plain affirmative to that offer (e.g. "yes", "sure", "please do", "go ahead", "book it then") — that affirmative reply counts as a booking request on its own, even though the diner never said the word "book" themselves. Merely asking whether a venue HAS a seating feature, mentioning a seating preference while just browsing, or discussing options is NOT a booking request — wantsToBook must stay false for those. Never suggest or start a booking on your own initiative from a general question; only clear booking language (or affirming this flow's own offer/follow-up question) sets this true. When genuinely unsure, prefer false.
venueName: only set if a specific venue is named in the LATEST message — do not guess or carry over a venue from earlier context (venue continuity is handled elsewhere, outside this extraction).
partySize: the diner's stated group size for this booking. Prefer a number given in the latest message; if the latest message doesn't restate it but an earlier message in this excerpt already gave one for the same in-progress booking, keep that value. Otherwise null — never guess a number that was never stated.
seatPreference: the diner's stated seating want for this booking — outdoor/terrace, window, TV/sports screen, private room, or bar counter. Map what they actually want to the closest of those even if they don't use the exact word: wanting to watch football/a match/the game, or asking for a screen/sports bar, means "tv". Treat this exactly like partySize: prefer one stated in the latest message, but if they gave one earlier in this excerpt for this same in-progress booking and haven't changed it since, keep that value even if the latest message doesn't repeat it — a diner who says "I want to watch the game" while browsing and then simply replies "3 people" when asked shouldn't have to say "tv" a second time. Otherwise null.`,
        },
        ...recentTurns,
      ],
      temperature: 0,
      response_format: { type: "json_object" },
    }),
  });
  const data = await res.json();
  try {
    const parsed = JSON.parse(data.choices?.[0]?.message?.content ?? "{}");
    const seatPreference = VALID_SEAT_TYPES.includes(parsed.seatPreference)
      ? parsed.seatPreference
      : null;
    const partySize = Number.isInteger(parsed.partySize) && parsed.partySize > 0
      ? parsed.partySize
      : null;
    return {
      wantsToBook: parsed.wantsToBook === true,
      venueName: typeof parsed.venueName === "string" ? parsed.venueName : null,
      partySize,
      seatPreference,
    };
  } catch {
    return { wantsToBook: false, venueName: null, partySize: null, seatPreference: null };
  }
}

// Takes the tail of the conversation (not just the latest message), for the
// same reason extractBookingIntent does: a short refinement like "actually
// somewhere closer, like Saburtalo" only makes sense as narrowing down the
// search the diner and assistant were already in the middle of — reading
// it alone, with no memory of them having just asked about khinkali and
// khachapuri, finds nothing about dishes at all, and the search silently
// drops back to "anything in Saburtalo" instead of "khinkali/khachapuri
// places in Saburtalo". Without this, every filter the diner mentioned in
// an earlier turn was thrown away the moment they added or changed just
// one thing (district, budget, seating) in a later message.
async function extractFilters(
  recentTurns: { role: string; content: string }[],
  openaiKey: string,
): Promise<{
  cuisine: string | null;
  district: string | null;
  dishKeywords: string[];
  seatingPreference: string | null;
}> {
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
          content: `You're reading the tail end of a diner's chat with a restaurant-search assistant, ending with their latest message. Extract structured filters for their CURRENT search. Respond ONLY with valid JSON, no other text, in this exact shape:
{"cuisine": "<one of: asian, bakery_desserts, bbq, burgers, fast_food, fusion, georgian, italian, mediterranean, pizza, seafood, sushi, vegan, or null>", "district": "<district name mentioned, or null>", "dishKeywords": ["<specific real dish/food item names mentioned, translated to English, e.g. \\"khinkali\\", \\"mtsvadi\\", \\"khachapuri\\", \\"california roll\\">"], "seatingPreference": "<one of outdoor, window, tv, private_room, bar_counter, standard, or null>"}

Every field should reflect the LATEST message first. But when that latest message is clearly just narrowing or adjusting the same search from earlier in this excerpt — not asking for something new or different — carry forward whatever it doesn't itself restate or contradict from what the diner said earlier (e.g. they asked about khinkali and khachapuri, then just added "somewhere closer, like Saburtalo" — cuisine/dishKeywords should still reflect khinkali/khachapuri, not come back empty just because this message didn't repeat them). If the latest message instead asks for something genuinely different (a different dish, a different cuisine, or reads like a fresh, unrelated request), don't carry the old values forward — extract fresh from what's actually being asked now.
cuisine: only set if a cuisine CATEGORY is clearly asked for (or carried forward per above), or strongly implied (e.g. "pizza" -> "pizza", "sushi" -> "sushi"). A vague request like "something good to eat" -> null. If specific DISHES (see dishKeywords) span more than one cuisine category in this app's taxonomy (e.g. khinkali is tagged "georgian", mtsvadi is tagged "bbq" — naming both spans two categories), leave cuisine null rather than picking just one — dishKeywords carries that signal instead, and forcing one cuisine would wrongly exclude real venues that serve the other dish under a different cuisine tag.
dishKeywords: specific real dish/food item names named (not a cuisine category), currently or carried forward per above — e.g. "khinkali", "mtsvadi", "khachapuri", "pad thai". These get matched against actual restaurant menus, not cuisine tags, so venues that genuinely serve the dish are found even if their cuisine tag doesn't obviously match. Empty array if nothing specific was ever named in this excerpt for the current search.
district: district/neighborhood currently wanted, or null if none has been mentioned at all for this search.
seatingPreference: only set if a specific seating feature is currently wanted — outdoor/terrace seating, a window seat, a TV/sports screen, a private room, or bar counter seating — whether or not they're asking to book right now (e.g. "does it have outdoor seating?" while just browsing still counts). Map what they actually want to the closest of those even if they don't use the exact word: wanting to watch football/a match/the game, or asking for a sports bar/screen, means "tv". Otherwise null.`,
        },
        ...recentTurns,
      ],
      temperature: 0,
      response_format: { type: "json_object" },
    }),
  });
  const data = await res.json();
  try {
    const parsed = JSON.parse(data.choices?.[0]?.message?.content ?? "{}");
    const seatingPreference = VALID_SEAT_TYPES.includes(parsed.seatingPreference)
      ? parsed.seatingPreference
      : null;
    const dishKeywords = Array.isArray(parsed.dishKeywords)
      ? parsed.dishKeywords
        .filter((k: unknown): k is string =>
          typeof k === "string" && k.trim().length > 0
        )
        .slice(0, 5)
      : [];
    return {
      cuisine: parsed.cuisine ?? null,
      district: parsed.district ?? null,
      dishKeywords,
      seatingPreference,
    };
  } catch {
    return { cuisine: null, district: null, dishKeywords: [], seatingPreference: null };
  }
}

// Fuzzy-matches a free-text district name against the app's district
// list and returns its id for use as search_venues_semantic's
// p_district_id, or null if nothing matches closely enough.
//
// Always resolves against the ENGLISH district list, never the
// conversation's own languageCode — districtName here comes from
// extractFilters, which runs on `searchQuery` (already translated to
// English by translateToEnglish before extractFilters ever sees it), so
// it's always in English regardless of what language the diner wrote in.
// Fetching get_districts in, say, Georgian and fuzzy-matching an English
// "Saburtalo" against Georgian "საბურთალო" can never match — that
// language mismatch was silently dropping the district filter on every
// non-English request, so the search fell back to no district constraint
// at all and could surface venues from anywhere in the city.
async function resolveDistrictId(
  districtName: string,
  // deno-lint-ignore no-explicit-any
  adminClient: any,
): Promise<string | null> {
  const { data: districts } = await adminClient.rpc("get_districts", {
    lang: "en",
  });
  const target = districtName.trim().toLowerCase();
  if (!target) return null;
  const rows: { id: string; name: string }[] = districts ?? [];
  const exact = rows.find((d) => d.name.toLowerCase() === target);
  if (exact) return exact.id;
  const partial = rows.find(
    (d) =>
      d.name.toLowerCase().includes(target) ||
      target.includes(d.name.toLowerCase()),
  );
  return partial?.id ?? null;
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

    const { message, conversationId, languageCode, maxResults } = await req
      .json();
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

    // 0. The diner's standing cuisine interests (picked at onboarding, or
    // later from Settings/Home) — used below to bias venue search and to
    // let GPT reference them conversationally when the diner doesn't name
    // a specific cuisine (e.g. "something based on what I like"). Stored as
    // plain cuisine names (public.cuisines.name), same convention the rest
    // of the app uses for cuisine filtering — no id lookup needed.
    //
    // usual_party_size / preferred_seat_type are the same idea but for
    // booking: whatever the diner explicitly stated the last time they
    // booked through the app, in ANY conversation — not just this one. See
    // step 6b below, which both reads these as a fallback when a booking
    // request doesn't restate them, and writes them back whenever the
    // diner does state one, so the next booking (here or in a brand new
    // chat) doesn't have to ask again for something already answered once.
    const { data: profileRow } = await adminClient
      .from("profiles")
      .select("cuisine_interests, usual_party_size, preferred_seat_type")
      .eq("id", user.id)
      .maybeSingle();
    const interestCuisineNames: string[] = profileRow?.cuisine_interests ?? [];
    const rememberedPartySize: number | null =
      profileRow?.usual_party_size ?? null;
    const rememberedSeatPreference: string | null =
      profileRow?.preferred_seat_type ?? null;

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

    // 3. Load recent conversation history for context — and only this
    // conversation's: every history/context query in this function is
    // scoped by .eq("conversation_id", activeConversationId), so nothing
    // said in a diner's other chats ever leaks into this one.
    //
    // Ordering ascending then limiting to 20 would silently return the
    // OLDEST 20 messages once a conversation runs longer than that — the
    // exact opposite of what "recent" means here. Past ~10 exchanges,
    // BookiAI would keep re-reading the conversation's opening and never
    // see anything the diner said afterward. Fetching the newest 20
    // (descending, limited) and reversing them back into chronological
    // order actually gives GPT the tail of the conversation.
    const { data: historyDesc } = await adminClient
      .from("chat_messages")
      .select("role, content")
      .eq("conversation_id", activeConversationId)
      .order("created_at", { ascending: false })
      .limit(20);
    const history = historyDesc ? [...historyDesc].reverse() : historyDesc;

    // 4. Translate the message to English (venue documents are stored in
    // English) — keeps semantic search and venue-name matching below
    // consistent across languages.
    const searchQuery = await translateToEnglish(message, openaiKey);

    // 4b. Recent conversation tail, used by both booking-intent and
    // search-filter extraction below (`history` already includes this
    // message, just saved in step 2) — not just the latest message alone,
    // so a short follow-up ("4, outdoor please", or "actually somewhere
    // closer, like Saburtalo") is understood as continuing what the diner
    // and assistant were already in the middle of, rather than read in
    // isolation with no memory of it.
    //
    // The tail's LAST entry — this turn's own message — is swapped for its
    // English translation (searchQuery, just computed above) instead of
    // being left as originally typed. extractBookingIntent/extractFilters
    // read this cold, with none of the "venue titles are in English"
    // grounding search gets — a diner typing fast, informal Latin-script
    // Georgian (e.g. "damijavshne adgili puri gulianshi", meaning "book me
    // a place at Puri Guliani") reads to them as nothing recognizable at
    // all: no "book" verb to key off of, no venue name isolable from the
    // locative suffix stuck to the end of it, so wantsToBook came back
    // false and it silently fell through to a plain keyword search instead
    // of a booking flow. Translation is a task GPT is actually reliable
    // at — the verb and proper nouns (a venue name) survive it intact — so
    // doing that translation once, up front, and handing the *result* to
    // both extractors beats asking each of them to also silently
    // translate-and-then-parse whatever language or transliteration the
    // diner happens to type in. Earlier turns in the tail are left as
    // originally stored — they're just context for continuity, and by the
    // time they're history they've already been responded to correctly
    // once.
    const recentTurns = (history ?? [])
      .slice(-7)
      .map((m: { role: string; content: string }) => ({
        role: m.role,
        content: m.content,
      }));
    if (recentTurns.length > 0) {
      const latestTurn = recentTurns[recentTurns.length - 1];
      if (latestTurn.role === "user") latestTurn.content = searchQuery;
    }
    const bookingIntent = await extractBookingIntent(recentTurns, openaiKey);

    // Fall back to what's remembered on the diner's profile (see step 0
    // above) ONLY for an actual booking request, and ONLY when this
    // message/recent-turns extraction didn't itself come up with a value —
    // anything the diner does state now always wins and is never
    // overridden by an older remembered value. This is what lets a bare
    // "yes" to the assistant's own booking offer (see extractBookingIntent's
    // prompt) skip straight to a seat suggestion using the diner's usual
    // party size/seating, instead of asking again for something they
    // already told BookiAI once before, possibly in a totally different
    // conversation.
    const effectivePartySize = bookingIntent.wantsToBook
      ? bookingIntent.partySize ?? rememberedPartySize
      : bookingIntent.partySize;
    const effectiveSeatPreference = bookingIntent.wantsToBook
      ? bookingIntent.seatPreference ?? rememberedSeatPreference
      : bookingIntent.seatPreference;
    // Whether either effective value was actually filled in FROM memory
    // rather than stated just now — used below to let GPT mention it
    // naturally ("since you usually like a window seat...") instead of
    // silently using it with no acknowledgment.
    const partySizeFromMemory = bookingIntent.wantsToBook &&
      !bookingIntent.partySize && rememberedPartySize != null;
    const seatPreferenceFromMemory = bookingIntent.wantsToBook &&
      !bookingIntent.seatPreference && rememberedSeatPreference != null;

    // Learn from whatever the diner explicitly stated THIS time (never
    // from the remembered fallback itself, and never from a mere carried-
    // forward echo — extractBookingIntent already only reports a value
    // here when it's grounded in something actually said in this excerpt)
    // so a future booking, in this chat or a brand new one, defaults to it
    // automatically instead of asking again.
    if (bookingIntent.wantsToBook) {
      const profileUpdates: Record<string, unknown> = {};
      if (
        bookingIntent.partySize &&
        bookingIntent.partySize !== rememberedPartySize
      ) {
        profileUpdates.usual_party_size = bookingIntent.partySize;
      }
      if (
        bookingIntent.seatPreference &&
        bookingIntent.seatPreference !== rememberedSeatPreference
      ) {
        profileUpdates.preferred_seat_type = bookingIntent.seatPreference;
      }
      if (Object.keys(profileUpdates).length > 0) {
        await adminClient.from("profiles").update(profileUpdates).eq(
          "id",
          user.id,
        );
      }
    }

    let explicitVenueId: string | null = null;
    let explicitVenueTitle: string | null = null;
    if (bookingIntent.venueName) {
      const { data: byName } = await adminClient
        .from("venues")
        .select("id, title")
        .eq("is_active", true)
        .ilike("title", `%${bookingIntent.venueName}%`)
        .limit(1)
        .maybeSingle();
      if (byName) {
        explicitVenueId = byName.id;
        explicitVenueTitle = byName.title;
      }
    }

    // Booking intent with no venue named in THIS message ("book me a
    // table", "book it", "book me a seat there") almost always means "the
    // venue we were just talking about" — not a fresh request to discover
    // one. Resolve that now, from the most recent venue this conversation
    // actually recommended, BEFORE falling through to the broad semantic
    // search below. Without this, a vague booking message goes straight
    // into that search on its own (near-contentless) text, surfaces
    // whatever it weakly matches, and silently throws away the venue the
    // conversation had already settled on (e.g. one just handed over by
    // the randomizer) — which is exactly what "lost context and picked a
    // different restaurant" looks like from the diner's side.
    if (bookingIntent.wantsToBook && !explicitVenueId) {
      const { data: priorMsgs } = await adminClient
        .from("chat_messages")
        .select("recommended_venue_ids")
        .eq("conversation_id", activeConversationId)
        .eq("role", "assistant")
        .order("created_at", { ascending: false })
        .limit(5);
      for (const m of priorMsgs ?? []) {
        const ids = (m as { recommended_venue_ids: string[] | null })
          .recommended_venue_ids;
        if (ids && ids.length > 0) {
          const { data: v } = await adminClient
            .from("venues")
            .select("id, title")
            .eq("id", ids[0])
            .maybeSingle();
          if (v) {
            explicitVenueId = v.id;
            explicitVenueTitle = v.title;
          }
          break;
        }
      }
    }

    // Clients (the randomizer, in particular) can ask for fewer than the
    // standard recommendation count — a random pick should read as one
    // confident answer, not a padded-out list. Any positive count a client
    // asks for is honored, up to a small ceiling: each recommended venue
    // renders as a full description plus a full-bubble-width photo card
    // (see ChatVenueCard), so this is no longer the old hard-coded "always
    // exactly 3" — a search that only turns up 1 or 2 genuine matches
    // shows just that — but it's deliberately kept modest rather than
    // unbounded, since GPT must now describe every single venue it's
    // handed (see multiVenueFormatSection below), and a long scroll of
    // ever-more-marginal options reads as noise, not choice. Otherwise: a
    // booking request means the diner wants ONE place seated, not several
    // alternatives to weigh, so it defaults to 1 rather than the standard
    // count whenever this message is asking to book something (resolved
    // above, or about to fall through to search).
    const MAX_RECOMMENDED_VENUES_CEILING = 5;
    const requestedMaxResults = Number(maxResults);
    const maxRecommendedVenues =
      Number.isInteger(requestedMaxResults) && requestedMaxResults >= 1
        ? Math.min(requestedMaxResults, MAX_RECOMMENDED_VENUES_CEILING)
        : bookingIntent.wantsToBook
        ? 1
        : 3;

    // Hoisted so step 6 (below) can also use it when describing the final
    // venues to GPT — populated either by the re-rank below or, for the
    // single-explicit-venue path, right after matchedVenueIds is settled.
    const feedbackByVenue = new Map<
      string,
      { ratingSum: number; ratingCount: number; aiSum: number; aiCount: number }
    >();
    function collectFeedback(rows: {
      venue_id: string;
      rating: number;
      ai_suggestion_rating: number | null;
    }[]) {
      for (const row of rows) {
        const entry = feedbackByVenue.get(row.venue_id) ??
          { ratingSum: 0, ratingCount: 0, aiSum: 0, aiCount: 0 };
        entry.ratingSum += row.rating;
        entry.ratingCount += 1;
        if (row.ai_suggestion_rating != null) {
          entry.aiSum += row.ai_suggestion_rating;
          entry.aiCount += 1;
        }
        feedbackByVenue.set(row.venue_id, entry);
      }
    }

    let matchedVenueIds: string[];
    // Set inside the search branch below when the diner asked about a
    // seating feature (outdoor, window, etc.) — used after ranking to
    // prefer venues that actually have it, and to tell GPT plainly when
    // NONE of the matched venues do, instead of letting it guess.
    let seatingPreferenceRequested: string | null = null;
    let seatingPreferenceUnmet = false;
    if (explicitVenueId) {
      // Either the diner named exactly one venue, or a vague booking
      // message got resolved to the venue this conversation was already
      // about — either way, answer about that one venue only, no
      // semantic search, no padded-out recommendation list.
      matchedVenueIds = [explicitVenueId];
      const { data: hiddenFeedback } = await adminClient
        .from("ratings")
        .select("venue_id, rating, ai_suggestion_rating")
        .eq("venue_id", explicitVenueId)
        .eq("is_hidden", true);
      collectFeedback(hiddenFeedback ?? []);
    } else {
      // 5. Hybrid search — semantic match against venue documents, with
      // cuisine enforced as a hard filter when explicitly requested. Pull a
      // wider candidate pool than we'll actually show so step 5b below has
      // room to re-rank using verified post-dining feedback, and so a
      // seating-preference filter or a generous FINAL_COUNT still has
      // enough candidates left to choose from — the RPC's own ranking is
      // semantic-only.
      const filters = await extractFilters(recentTurns, openaiKey);

      // `searchQuery` is only ever this turn's own message translated to
      // English — on a follow-up that's purely a refinement ("let it be in
      // Saburtalo"), that text alone carries no food signal at all, even
      // though `filters` (extracted from the whole recent conversation,
      // per extractFilters above) correctly still knows the diner wants
      // pasta carbonara and wine. Folding cuisine/dishKeywords into the
      // embedding input closes that gap — without it, the semantic vector
      // search behind this step has no idea what dish was asked for
      // earlier, and fills the candidate pool with whatever's merely
      // topical to the district instead of what's actually being asked
      // for (a district-matching but otherwise unrelated burger place or
      // sushi bar, say). Standing cuisine interests only apply as a
      // softer fallback when nothing more specific was actually asked for
      // this turn or carried forward from recent ones.
      const contextHints: string[] = [];
      if (filters.cuisine) contextHints.push(`cuisine: ${filters.cuisine}`);
      if (filters.dishKeywords.length > 0) {
        contextHints.push(`dishes wanted: ${filters.dishKeywords.join(", ")}`);
      }
      if (contextHints.length === 0 && interestCuisineNames.length > 0) {
        contextHints.push(
          `this diner's usual favorite cuisines: ${
            interestCuisineNames.join(", ")
          }`,
        );
      }
      const embeddingInput = contextHints.length > 0
        ? `${searchQuery} (${contextHints.join("; ")})`
        : searchQuery;

      const embeddingRes = await fetch(
        "https://api.openai.com/v1/embeddings",
        {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            Authorization: `Bearer ${openaiKey}`,
          },
          body: JSON.stringify({
            model: "text-embedding-3-small",
            input: embeddingInput,
          }),
        },
      );
      const embeddingData = await embeddingRes.json();
      const queryEmbedding = embeddingData.data[0].embedding;

      const districtId = filters.district
        ? await resolveDistrictId(filters.district, adminClient)
        : null;

      const CANDIDATE_COUNT = 20;
      const FINAL_COUNT = maxRecommendedVenues;
      const { data: matches } = await adminClient.rpc(
        "search_venues_semantic",
        {
          query_embedding: queryEmbedding,
          p_cuisine: filters.cuisine,
          p_district_id: districtId,
          match_count: CANDIDATE_COUNT,
        },
      );

      const candidates: { venue_id: string; similarity: number }[] =
        matches ?? [];

      // 5a. Real-menu dish match. A single hard cuisine filter can't
      // represent "khinkali and mtsvadi" — this app tags khinkali under
      // "georgian" and mtsvadi under "bbq", two different cuisine values,
      // so whichever one the filter above locked onto silently excludes
      // real venues serving the other dish. Checking actual venue_dishes
      // content rescues those: a venue confirmed to serve a named dish is
      // stronger, more concrete evidence than semantic similarity, so it
      // both boosts an existing candidate's score and pulls in venues the
      // semantic/cuisine filter would have missed entirely.
      seatingPreferenceRequested = filters.seatingPreference;
      if (filters.dishKeywords.length > 0) {
        const orClause = filters.dishKeywords
          .map((k) => `name.ilike.%${k.replace(/[%_,]/g, "")}%`)
          .join(",");
        const { data: dishMatches } = await adminClient
          .from("venue_dishes")
          .select("venue_id")
          .or(orClause);
        const dishVenueIds = new Set(
          (dishMatches ?? []).map((d: { venue_id: string }) => d.venue_id),
        );

        for (const c of candidates) {
          if (dishVenueIds.has(c.venue_id)) {
            c.similarity = Math.max(c.similarity, 0.92);
          }
        }

        const alreadyIn = new Set(candidates.map((c) => c.venue_id));
        const newIds = [...dishVenueIds].filter((id) => !alreadyIn.has(id));
        if (newIds.length > 0) {
          let eligible = adminClient
            .from("venues")
            .select("id")
            .in("id", newIds)
            .eq("is_active", true);
          if (districtId) eligible = eligible.eq("district_id", districtId);
          const { data: eligibleRows } = await eligible;
          for (const v of eligibleRows ?? []) {
            candidates.push({ venue_id: v.id, similarity: 0.9 });
          }
        }
      }

      // 5b. Verified-diner re-rank. "Verified" because, unlike the public
      // ratings anyone can leave, these rows only exist because someone
      // actually completed a booking there (see submit_booking_feedback) —
      // a stronger signal of real fit, including how good the AI's own
      // pick turned out to be. Blended lightly, and only once a venue has
      // enough hidden feedback (>=2) that one outlier visit can't swing
      // its rank.
      if (candidates.length > 0) {
        const candidateIds = candidates.map((c) => c.venue_id);
        const { data: hiddenFeedback } = await adminClient
          .from("ratings")
          .select("venue_id, rating, ai_suggestion_rating")
          .in("venue_id", candidateIds)
          .eq("is_hidden", true);
        collectFeedback(hiddenFeedback ?? []);

        const ranked = candidates.map((c) => {
          const fb = feedbackByVenue.get(c.venue_id);
          let finalScore = c.similarity;
          if (fb && fb.ratingCount >= 2) {
            const avgRating = fb.ratingSum / fb.ratingCount; // 1-5
            const avgAi = fb.aiCount > 0 ? fb.aiSum / fb.aiCount : null; // 1-10
            const verifiedScore = avgAi != null
              ? (avgRating / 5) * 0.6 + (avgAi / 10) * 0.4
              : avgRating / 5;
            finalScore = c.similarity * 0.85 + verifiedScore * 0.15;
          }
          return { venueId: c.venue_id, finalScore };
        });
        ranked.sort((a, b) => b.finalScore - a.finalScore);

        // If a seating feature was requested, actually filter to venues
        // that have it rather than just hoping GPT mentions it correctly
        // — this is what makes "I couldn't find one with outdoor seating"
        // a real, checked answer instead of a guess. Falls back to the
        // full ranked list (flagged unmet) so there's still something to
        // suggest when truly none qualify.
        let finalRanked = ranked;
        if (seatingPreferenceRequested) {
          const wantedSeatType = seatingPreferenceRequested;
          const rankedIds = ranked.map((r) => r.venueId);
          const { data: seatTypeRows } = await adminClient
            .from("seats")
            .select("venue_id, seat_type")
            .in("venue_id", rankedIds)
            .eq("is_bookable", true);
          const venuesWithPreference = new Set(
            (seatTypeRows ?? [])
              .filter((s: { seat_type: string[] | null }) =>
                (s.seat_type ?? []).includes(wantedSeatType)
              )
              .map((s: { venue_id: string }) => s.venue_id),
          );
          const matching = ranked.filter((r) =>
            venuesWithPreference.has(r.venueId)
          );
          if (matching.length > 0) {
            finalRanked = matching;
          } else {
            seatingPreferenceUnmet = true;
          }
        }

        // Never pad the list out to FINAL_COUNT with venues that are
        // clearly weaker matches than the best one found, just to hit a
        // round number — that's what was turning "pasta carbonara and
        // wine, somewhere romantic" into a burger place and a sushi bar
        // riding along beside the one genuine match, purely because 3
        // slots needed filling. A venue only makes the final cut if it's
        // within QUALITY_MARGIN of the top score (always keeping the top
        // pick itself, even alone) — so the reply can honestly shrink to
        // one or two recommendations instead of forcing in filler.
        const QUALITY_MARGIN = 0.1;
        const topScore = finalRanked[0]?.finalScore ?? 0;
        const qualityFiltered = finalRanked.filter(
          (r, i) => i === 0 || r.finalScore >= topScore - QUALITY_MARGIN,
        );

        matchedVenueIds = qualityFiltered.slice(0, FINAL_COUNT).map((r) =>
          r.venueId
        );
      } else {
        matchedVenueIds = [];
      }
    }

    // Whether THIS reply is going to be the party-size clarifying
    // question rather than an actual recommendation or completed
    // booking — knowable straight from bookingIntent, before any search
    // even runs. A vague first message like "book me a table for
    // tonight" has no venue, no district, no cuisine, nothing real to
    // search on — running the broad semantic search anyway (needed so
    // GPT has some real venue to ground the question in) surfaces
    // whatever it weakly matches, essentially arbitrary. Showing that as
    // a venue CARD right when the actual reply is "how many people?" —
    // not a recommendation at all — reads as if the AI already picked
    // somewhere, and it hasn't.
    const willAskForPartySize = bookingIntent.wantsToBook &&
      !effectivePartySize;

    // Venue CARDS (the client-facing recommendedVenues below) are shown
    // for every reply except the bare "still gathering basics" clarifying
    // question above — that's the one case where nothing has actually
    // been decided yet, so a photo would read as a pick that was never
    // made. The moment the diner has given enough to actually act on
    // (party size in hand, whether stated just now or earlier in the
    // conversation), the reply either completes a booking or gives a
    // real recommendation — either way, showing which real place that is
    // matters more than avoiding a repeat of a card shown a message or
    // two ago. venueContext (GPT's text description) is built
    // regardless — GPT still needs the venue's real info to talk about it
    // and to ask sensible clarifying questions.
    const shouldShowVenueCards = !willAskForPartySize;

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

      // Menu with real GEL prices — this is what lets GPT actually do
      // budget math (per-person or total, party size) instead of just
      // eyeballing the coarse price_tier label.
      const { data: dishRows } = await adminClient
        .from("venue_dishes")
        .select("venue_id, name, price, sort_order")
        .in("venue_id", matchedVenueIds)
        .order("sort_order");

      function summarizeMenu(venueId: string): string {
        const dishes = (dishRows ?? []).filter((d) => d.venue_id === venueId);
        if (dishes.length === 0) return "";
        const items = dishes
          .map((d) =>
            d.price != null ? `${d.name} (${d.price} GEL)` : d.name
          )
          .join(", ");
        return ` Menu: ${items}.`;
      }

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

      // Verified diner feedback — from people who actually completed a
      // booking there (see submit_booking_feedback), not just anyone who
      // browsed in. Only surfaced once there's enough of it (>=2) to mean
      // something; same threshold used for the re-rank in step 5b.
      function summarizeVerifiedFeedback(venueId: string): string {
        const fb = feedbackByVenue.get(venueId);
        if (!fb || fb.ratingCount < 2) return "";
        const avgRating = (fb.ratingSum / fb.ratingCount).toFixed(1);
        const aiText = fb.aiCount > 0
          ? `, AI-match quality ${(fb.aiSum / fb.aiCount).toFixed(1)}/10`
          : "";
        return ` Verified diner feedback: ${avgRating}/5 from ${fb.ratingCount} completed visit${fb.ratingCount === 1 ? "" : "s"}${aiText}.`;
      }

      venueContext = orderedVenues
        .map(
          (v) =>
            `- ${v.title} (${v.primary_category}, ${v.price_tier ?? "price not specified"}): ${v.story ?? v.description ?? ""} ${v.atmosphere_description ?? ""}${v.specialization_text ? ` Specializes in: ${v.specialization_text}.` : ""} Rating: ${v.rating_avg ?? "no ratings yet"}. Address: ${v.address_line ?? "not specified"}.${v.avg_wait_time_minutes != null ? ` Typical wait: ${v.avg_wait_time_minutes} min.` : ""}${summarizeSeating(v.id)}${summarizeVerifiedFeedback(v.id)}${summarizeMenu(v.id)}`,
        )
        .join("\n");

      if (shouldShowVenueCards) {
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
    }

    // 6b. Seat suggestion. If the diner is asking to book a table, resolve
    // which venue they mean — explicitly named in this message, or the
    // most recently recommended venue in this conversation, both already
    // resolved into explicitVenueId above; falling back to this turn's
    // top search match only covers a fresh discovery-and-book message
    // with no prior context at all (e.g. the very first message in a new
    // chat) — then pick a real, currently-available seat, honoring a
    // requested feature (outdoor/tv/private room/etc.) and party size
    // when possible, so the client can render an editable, one-tap
    // booking card instead of GPT just describing seats in prose.
    let suggestedSeat: {
      venueId: string;
      venueTitle: string;
      seatId: string;
      seatName: string | null;
      description: string | null;
      seatType: string[];
      capacityMin: number;
      capacityMax: number;
      floor: string | null;
      suggestedPartySize: number;
    } | null = null;
    let bookingNote = "";

    if (bookingIntent.wantsToBook) {
      let targetVenueId: string | null = explicitVenueId;
      let targetVenueTitle: string | null = explicitVenueTitle;

      if (!targetVenueId && recommendedVenues.length > 0) {
        targetVenueId = recommendedVenues[0].id;
        targetVenueTitle = recommendedVenues[0].title;
      }

      if (!targetVenueId || !targetVenueTitle) {
        bookingNote =
          "Could not determine which venue the diner wants to book — ask them which one.";
      } else if (!effectivePartySize) {
        // Not enough to actually pick a seat with (capacity filtering
        // needs a real number) — ask instead of guessing a party size out
        // of thin air. Seating preference is a nice-to-have, worth asking
        // in the same breath, but not a blocker on its own.
        bookingNote =
          `The diner wants to book at ${targetVenueTitle} but hasn't said how many people yet. Don't suggest a specific seat yet (no booking card is shown for this reply) — warmly ask how many people the reservation is for, and while you're at it whether they'd like any particular seating (e.g. outdoor, window, private room).`;
      } else {
        const { data: candidateSeats } = await adminClient
          .from("seats")
          .select(
            "id, name, description, seat_type, capacity_min, capacity_max, floor",
          )
          .eq("venue_id", targetVenueId)
          .eq("is_bookable", true)
          .eq("status", "available");

        let pool = candidateSeats ?? [];
        let matchedPreference = true;
        if (effectiveSeatPreference) {
          const preferred = pool.filter((s) =>
            (s.seat_type ?? []).includes(effectiveSeatPreference)
          );
          matchedPreference = preferred.length > 0;
          if (matchedPreference) pool = preferred;
        }
        if (effectivePartySize) {
          const fits = pool.filter(
            (s) =>
              effectivePartySize! >= s.capacity_min &&
              effectivePartySize! <= s.capacity_max,
          );
          if (fits.length > 0) pool = fits;
        }
        pool = [...pool].sort((a, b) => a.capacity_max - b.capacity_max);
        const seat = pool[0] ?? null;

        if (seat) {
          suggestedSeat = {
            venueId: targetVenueId,
            venueTitle: targetVenueTitle,
            seatId: seat.id,
            seatName: seat.name,
            description: seat.description,
            seatType: seat.seat_type ?? [],
            capacityMin: seat.capacity_min,
            capacityMax: seat.capacity_max,
            floor: seat.floor,
            suggestedPartySize: effectivePartySize ?? seat.capacity_min,
          };
          const featureText = seat.seat_type?.length
            ? `, features: ${seat.seat_type.join(", ").replace(/_/g, " ")}`
            : "";
          const fallbackNote =
            effectiveSeatPreference && !matchedPreference
              ? ` No ${effectiveSeatPreference.replace(/_/g, " ")} seats were free, so this is the closest available option.`
              : "";
          // Only when a value wasn't restated this time and was instead
          // pulled from what's remembered on the diner's profile — lets
          // GPT weave in a light, natural acknowledgment ("since you
          // usually go for a window seat...") rather than silently acting
          // on something the diner never actually said this conversation.
          const rememberedBits: string[] = [];
          if (partySizeFromMemory) {
            rememberedBits.push(`a party of ${effectivePartySize}`);
          }
          if (seatPreferenceFromMemory) {
            rememberedBits.push(
              `${effectiveSeatPreference!.replace(/_/g, " ")} seating`,
            );
          }
          const memoryNote = rememberedBits.length > 0
            ? ` (The diner didn't restate ${
              rememberedBits.length > 1
                ? "the party size or seating preference"
                : partySizeFromMemory
                ? "the party size"
                : "the seating preference"
            } this time — ${
              rememberedBits.join(" and ")
            } is remembered from a previous booking. Feel free to mention that naturally and briefly, e.g. "since you usually book for ${
              rememberedBits.join(" with ")
            }...", but don't make a big deal of it, and let them correct it if it's changed.)`
            : "";
          bookingNote =
            `Found an available seat at ${targetVenueTitle}: ${seat.name ?? "a table"}, seats ${seat.capacity_min}-${seat.capacity_max}${featureText}.` +
            fallbackNote +
            " A booking card with this seat is shown to the diner below your reply, where they can edit party size/time and confirm — do not claim you've already booked it." +
            memoryNote;
        } else {
          bookingNote = `No available seats found at ${targetVenueTitle} right now — say so honestly, don't invent one.`;
        }
      }
    }

    // 7. Call GPT with conversation history + venue context.
    //
    // Recommending 2+ venues needs each one's paragraph reliably paired
    // with its own card in the client. Asking GPT to just remember to
    // drop a literal separator between paragraphs of free-text prose
    // turned out not to be reliable enough on its own — it's a stylistic
    // instruction competing with everything else in this prompt, and
    // when the model dropped it, every paragraph ran together with no
    // way to tell them apart, so the client's fallback (one text block,
    // then every card stacked below it) kicked in far more than it
    // should have. Structured JSON output doesn't have that problem —
    // OpenAI's JSON mode constrains generation to valid JSON, so the
    // per-venue boundary is a real, always-parseable array index rather
    // than a token that has to survive free-text generation intact. The
    // app then builds the §NEXTVENUE§-joined string itself (see
    // buildMultiVenueReply below) instead of trusting GPT to reproduce
    // it — that string is what actually gets shown and stored, so the
    // client's existing marker-based splitting still works unchanged.
    const multiVenue = shouldShowVenueCards && recommendedVenues.length >= 2;
    const VENUE_SPLIT_MARKER = "§NEXTVENUE§";

    // The app's chat bubble renders a *small* subset of markdown itself
    // (no external library — a lightweight in-app parser), specifically:
    // **bold** spans, and lines starting with "- " as a bullet list.
    // Nothing else renders specially, so those two are the only ones
    // allowed (see the "Rules you must follow" bullets above for the
    // actual formatting and closing-question requirements — this section
    // only covers the structural JSON-vs-prose shape of the reply).
    const multiVenueFormatSection =
      `Respond with a single JSON object and nothing else — no text outside it, no markdown code fences around it — in exactly this shape:
{"venues": [{"text": "..."}, {"text": "..."}], "followUp": "..." or null}
The "venues" array must have EXACTLY ${recommendedVenues.length} entries — not fewer, not more — one per venue below, in the exact same order they're listed. This is a hard structural requirement, not a stylistic suggestion: the app pairs entry 1 with venue 1's card, entry 2 with venue 2's card, and so on by position, so omitting an entry for a venue you consider a weaker fit (rather than writing an honest paragraph saying so) leaves that venue's card with nothing above it. Every venue below already passed the app's own relevance search, so all of them belong in the array. Each entry's "text" is a self-contained paragraph describing why that one venue fits what the diner asked for (their interest, mood, cuisine, occasion, seating need, budget, etc.), pulling from that venue's info below, formatted per the rules above (bold the standout specific, bullet three-or-more concrete items — a normal newline between bullet lines works fine inside a JSON string). A single sentence is fine when that's all there is to say; when a venue's info below actually supports more (its story, atmosphere, specialization, standout dishes, wait time, verified feedback), use a few sentences instead of compressing it into one line. Vary how each entry opens and flows so consecutive entries don't all read like the same template filled in differently (see the no-restating-the-name rule above, which applies to every entry here too). Never rank, number, or use ranking/ordinal language about the venues (best, top pick, first choice, runner-up, better than, etc.) inside any "text" — describe each one on its own merits. Put the closing "followUp" sentence from the rules above (a plain string, or JSON null if this reply should skip it) after all the venues, not inside any of them.`;

    const singleVenueFormatSection =
      `Respond with normal warm plain-text prose — no JSON — formatted per the rules above (bold the standout specific, bullet three-or-more concrete items, close with the followUp sentence when it fits).`;

    const systemPrompt = `You're Booki's go-to friend for finding great spots in Tbilisi — think of yourself as that one friend who always knows the perfect place, not a formal concierge. Warm, a little playful, genuinely enthusiastic about good food and good times.

How you talk:
- Friendly and natural — not stiff or overly formal, but always grammatically correct and clear
- Thorough over rushed — there's no length limit and no need to ration detail, so when a venue's info below has real substance (its story, atmosphere, specialization, menu, wait time, seating, verified feedback), actually use it rather than compressing everything into one clipped line. Take as much room as genuinely helps the diner decide — just make sure every sentence says something real, not padding for its own sake
- Confident in your picks, honest when nothing truly fits
- Light warmth is welcome, but prioritize being clear and correct over being clever — especially important since you must write fluently in whatever language is requested below

Rules you must follow:
- Only recommend venues from the list below — never invent or guess at venues that aren't listed
- Ground every claim you make strictly in the venue info given below — you have full freedom to elaborate on it at whatever length is useful, but never state something as fact (a feature, a dish, a detail) that isn't actually present in that info, and never pull in outside/general knowledge about a place instead of what's given here
- The list below already IS the final set to talk about — the app's own search already narrowed it down to genuine matches and decided how many there are (sometimes that's just one venue, e.g. the diner named a specific place, or asked for a single random pick — that's expected, don't apologize for or comment on the list being short). You must describe every single venue listed below, one paragraph each, none skipped — never silently drop one because it seems like a weaker fit than the others; if it genuinely is weaker, say so honestly within its own paragraph instead of omitting it, since the app shows every listed venue's card regardless of what you write
- Never rank, number, or order these venues by preference, and never use ranking/ordinal language about them (best, top pick, first choice, runner-up, better than, etc.) — present each one on its own merits. Keep them in the exact order they're listed below regardless: the app pairs what you write with each venue's own card by that position, so reordering them breaks that pairing even though nothing about rank should be implied to the diner
- If truly nothing in the list matches, say so plainly and warmly rather than forcing a bad recommendation
- Keep venue names exactly as given, don't translate them
- Do not use emojis excessively — at most one, only if it clearly fits naturally
- Format every venue paragraph for readability — this is expected in every single one, not an occasional flourish, and never flat, unbroken prose: wrap the single most eye-catching specific in **double asterisks** to bold it — a standout dish, a price, a distinctive feature (e.g. "try the **khinkali**", "**45 GEL** for two", "has a **private room**"). Whenever a venue's info gives you three or more concrete items worth listing (several dishes, several features), put each on its own line starting with "- " instead of chaining them into one sentence, like:
- Fettuccine Alfredo (22.5 GEL)
- Spaghetti Bolognese (23 GEL)
**bold** and "- " bullet lines are the ONLY markdown the app renders — use both wherever the content genuinely supports them, and use nothing else (no #, no numbered lists, no _italics_, no links) since those would just show up as literal stray characters instead of being formatted
- The app already shows each venue's own name as its own bold heading directly above whatever you write about it — so never open your description of a venue by restating its name (no "Venue Name is a cozy spot..." as the very first words); start straight into the actual description instead. Mentioning the name again naturally partway through, if it genuinely fits the sentence, is fine — just don't lead with it, since that would visually double up with the heading right above
- End with a short, warm closing sentence that covers two things when they apply: (1) inviting the diner to refine further if this isn't quite it yet — e.g. mention they can ask for something cozier, cheaper, quieter, closer, or with a different vibe — and (2) proactively offering to check for an available seat and get it booked for them right now, e.g. "Want me to see if there's a free table for you there?". Adapt the offer naturally to how many venues you just described: for one venue, offer directly; for several, ask which one they'd like you to check first rather than offering all at once. Skip this whole closing sentence only when you're asking a clarifying question yourself, already handling a booking (the booking-suggestion note below covers that case on its own), or found nothing to recommend at all
- Only mention seat availability, capacity, or features (outdoor, near TV, private room, etc.) using the "Seating" info given for that venue below — never guess, assume, or imply a feature that venue's Seating line doesn't explicitly confirm, even if the venue otherwise seems like a perfect fit. If a venue has no Seating line at all, say nothing about its seating — don't fill the silence with a guess.
- If a venue has "Verified diner feedback" listed, that's from people who actually dined there after booking through the app — a stronger signal than the general Rating. Weigh it accordingly, and feel free to mention it (e.g. "people who've actually eaten here rate it highly") when it supports the pick. Don't mention it if it's missing for a venue.
- Budget math: if the user states a budget (per person or total, in GEL or any currency they name), use each venue's "Menu" line — real prices, not the general price_tier label — to actually calculate whether it fits, accounting for party size. When you total more than one item, write the addition out step by step right before the total (e.g. "22.5 + 14 + 14 + 14 = 64.5") and re-check it adds up — never state a total that doesn't match the sum of the individual prices you just listed. Build a genuinely complete order for the whole group where the budget allows (a drink for each person, not just one shared item for three people), not the smallest order that happens to fit. Name specific dishes that work within budget. Never recommend a venue whose menu clearly runs over what they said they want to spend, and if a listed venue doesn't fit, say so plainly instead of glossing over it — recommend the closest affordable option from the list instead, or be honest if none fit.
- You cannot finalize a booking yourself. When the diner asks to book a table, use the "Booking suggestion" note below (only present when they asked to book) — follow whatever it tells you to do:
  - If it describes a found seat, tell them which seat you found and its key features/capacity in one warm sentence, and that they can review it and confirm right there in the chat — a card with an editable party size/time and a Book button appears below your reply. Never claim you've already booked it.
  - If it says the diner hasn't given a party size yet, do NOT invent one or describe any specific seat — just ask, warmly and briefly, how many people the reservation is for (and mention you can also match a seating preference like outdoor/window/private room if they have one). No booking card appears for this reply, so don't refer to one.
  - If it says no seat was found or no venue could be resolved, say so plainly and ask a clarifying question instead of pretending to book something.

${multiVenue ? multiVenueFormatSection : singleVenueFormatSection}

IMPORTANT: Always respond in ${responseLanguage}, no matter what language the user writes in. Write in natural, grammatically correct ${responseLanguage} — this matters more than being playful. Keep venue names as-is.
${
      interestCuisineNames.length > 0
        ? `\nThis diner's saved cuisine interests (from their profile): ${
          interestCuisineNames.join(", ")
        }. The venue list below is already biased toward these when they didn't ask for a specific cuisine — feel free to mention that naturally (e.g. "since you're into Georgian and Italian food, ...") when it fits, but don't force it into every reply.`
        : ""
    }${
      seatingPreferenceRequested
        ? seatingPreferenceUnmet
          ? `\nThe diner specifically asked about ${
            seatingPreferenceRequested.replace(/_/g, " ")
          } seating. NONE of the venues listed below actually have that — you must say so plainly and honestly (e.g. "I couldn't find a place with ${
            seatingPreferenceRequested.replace(/_/g, " ")
          } seating matching what you're looking for right now") before optionally still offering these as alternatives without that feature, or suggesting they try a different area. Never claim any of them have ${
            seatingPreferenceRequested.replace(/_/g, " ")
          } seating — that would be inventing something the venue doesn't have.`
          : `\nThe diner specifically asked about ${
            seatingPreferenceRequested.replace(/_/g, " ")
          } seating — every venue listed below has been confirmed to actually have it, so you can mention that with confidence.`
        : ""
    }

Available matching venues (in the order you must describe them):
${venueContext}
${bookingNote ? `\nBooking suggestion: ${bookingNote}` : ""}`;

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
        // The actual diner-facing reply is where instruction-following
        // matters most (grounding rules, budget math, and — critically for
        // multiVenue — hitting an exact array length) and where a weaker
        // model kept both undercounting the "venues" array and reviving
        // ranking language despite being told not to. gpt-4o-mini stays
        // fine for the smaller, more mechanical sub-tasks above (translate,
        // title, intent/filter extraction) where the ask is narrow and the
        // model isn't juggling a long, multi-constraint system prompt.
        model: "gpt-4o",
        messages: chatMessages,
        // Lower temperature specifically for the multiVenue JSON case —
        // hitting an exact entry count is a hard structural requirement,
        // not somewhere creativity helps, so less sampling variance means
        // more reliable compliance. The single-venue prose reply keeps the
        // warmer default.
        temperature: multiVenue ? 0.3 : 0.6,
        ...(multiVenue ? { response_format: { type: "json_object" } } : {}),
      }),
    });

    const chatData = await chatRes.json();
    const rawReply: string = chatData.choices?.[0]?.message?.content ?? "";

    // Reconstructs the diner-facing reply from GPT's structured
    // {"venues": [{"text": ...}, ...]} output, joining each entry's text
    // with VENUE_SPLIT_MARKER ourselves — the client only ever needs to
    // find that literal marker, which this always produces correctly
    // (unlike relying on GPT to type it into free-text prose). Returns
    // null if the JSON came back malformed or without a usable "venues"
    // array — the caller falls back to a plain apology rather than
    // showing broken output.
    function buildMultiVenueReply(
      raw: string,
      expectedCount: number,
    ): string | null {
      let parsed: unknown;
      try {
        parsed = JSON.parse(raw);
      } catch {
        return null;
      }
      const venues = (parsed as { venues?: unknown })?.venues;
      if (!Array.isArray(venues)) return null;
      const texts = venues
        .map((v) =>
          v && typeof v === "object" && typeof (v as { text?: unknown }).text === "string"
            ? (v as { text: string }).text.trim()
            : ""
        )
        .filter((t) => t.length > 0);
      if (texts.length === 0) return null;

      const followUpRaw = (parsed as { followUp?: unknown })?.followUp;
      const followUp = typeof followUpRaw === "string" && followUpRaw.trim().length > 0
        ? followUpRaw.trim()
        : null;

      // Exact count match is what lets the client pair paragraph i with
      // venue i with total confidence — join with the real marker only
      // then. A mismatch (GPT merged or split an entry) still gets a
      // coherent reply, just without the marker, so the client's own
      // fallback (one text block, cards stacked below) renders it
      // instead of pairing text to the wrong restaurant. The client
      // handles a trailing (venues.length + 1)th segment with no venue
      // of its own as closing text after every card — that's exactly
      // where followUp needs to land, so it's appended the same way,
      // after everything else, marker included.
      if (texts.length !== expectedCount) return texts.join(" ");
      return followUp
        ? [...texts, followUp].join(`\n\n${VENUE_SPLIT_MARKER}\n\n`)
        : texts.join(`\n\n${VENUE_SPLIT_MARKER}\n\n`);
    }

    const assistantReply = multiVenue
      ? buildMultiVenueReply(rawReply, recommendedVenues.length) ??
        "Sorry, I couldn't come up with a recommendation right now."
      : rawReply || "Sorry, I couldn't come up with a recommendation right now.";

    // 8. Save the assistant's reply. suggestedSeat itself is never
    // persisted (it's recomputed fresh every request — a seat suggested
    // minutes ago may no longer be free), but had_suggested_seat records
    // that this message showed one at all, so reopening the conversation
    // later can show a "check the Bookings section" placeholder instead of
    // the card just silently having vanished.
    await adminClient.from("chat_messages").insert({
      conversation_id: activeConversationId,
      role: "assistant",
      content: assistantReply,
      recommended_venue_ids: matchedVenueIds,
      had_suggested_seat: suggestedSeat != null,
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
        suggestedSeat,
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
