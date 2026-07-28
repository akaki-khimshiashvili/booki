// supabase/functions/generate-venue-embedding/index.ts
import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

async function embedText(text: string, openaiKey: string): Promise<number[]> {
  const res = await fetch("https://api.openai.com/v1/embeddings", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${openaiKey}`,
    },
    body: JSON.stringify({
      model: "text-embedding-3-small",
      input: text,
    }),
  });
  const data = await res.json();
  if (!data.data?.[0]?.embedding) {
    throw new Error(`Embedding failed: ${JSON.stringify(data)}`);
  }
  return data.data[0].embedding;
}

function compileVenueDocument(venue: {
  title: string;
  primary_category: string;
  price_tier: string | null;
  address_line: string | null;
  district_name: string | null;
  description: string | null;
  story: string | null;
  differentiator: string | null;
  atmosphere_description: string | null;
  specialization_text: string | null;
  dietary_notes: string | null;
  bar_program_description: string | null;
  capacity_estimate: string | null;
  reservation_policy: string | null;
  seating_notes: string | null;
  parking_info: string | null;
  amenities: string[] | null;
  avg_wait_time_minutes: number | null;
  cuisines: string[];
  audience_tags: string[];
  dishes: {
    name: string;
    description: string | null;
    price: number | null;
    avg_prep_minutes: number | null;
  }[];
  seating_areas: {
    area_type: string;
    description: string | null;
    approx_capacity: number | null;
  }[];
}): string {
  const lines: string[] = [];

  lines.push(`Venue: ${venue.title}`);
  lines.push(`Category: ${venue.primary_category}`);
  if (venue.cuisines.length > 0)
    lines.push(`Cuisine: ${venue.cuisines.join(", ")}`);
  if (venue.price_tier) lines.push(`Price range: ${venue.price_tier}`);
  if (venue.district_name || venue.address_line) {
    lines.push(
      `Location: ${venue.district_name ?? ""}, ${venue.address_line ?? ""}`,
    );
  }
  if (venue.avg_wait_time_minutes != null) {
    lines.push(`Average wait time: ${venue.avg_wait_time_minutes} minutes`);
  }

  const storyText = venue.story ?? venue.description;
  if (storyText) lines.push(`\nDescription: ${storyText}`);
  if (venue.differentiator)
    lines.push(`What makes it different: ${venue.differentiator}`);
  if (venue.atmosphere_description)
    lines.push(`Atmosphere: ${venue.atmosphere_description}`);
  if (venue.audience_tags.length > 0) {
    lines.push(
      `Best suited for: ${venue.audience_tags.join(", ").replace(/_/g, " ")}`,
    );
  }

  if (venue.specialization_text)
    lines.push(`\nSpecializes in: ${venue.specialization_text}`);
  if (venue.dietary_notes)
    lines.push(`Dietary options: ${venue.dietary_notes}`);
  if (venue.bar_program_description)
    lines.push(`Drinks: ${venue.bar_program_description}`);

  if (venue.dishes.length > 0) {
    lines.push("\nSignature dishes:");
    for (const d of venue.dishes) {
      const priceStr = d.price != null ? ` — ${d.price} GEL` : "";
      const prepStr =
        d.avg_prep_minutes != null ? ` (about ${d.avg_prep_minutes} min)` : "";
      lines.push(
        `- ${d.name}${d.description ? `: ${d.description}` : ""}${priceStr}${prepStr}`,
      );
    }
  }

  if (venue.seating_areas.length > 0) {
    lines.push("\nSeating:");
    for (const s of venue.seating_areas) {
      const capStr =
        s.approx_capacity != null ? `, seats ${s.approx_capacity}` : "";
      lines.push(
        `- ${s.area_type.replace(/_/g, " ")}${s.description ? `: ${s.description}` : ""}${capStr}`,
      );
    }
  }
  if (venue.capacity_estimate)
    lines.push(`Total capacity: ${venue.capacity_estimate}`);
  if (venue.reservation_policy)
    lines.push(`Reservations: ${venue.reservation_policy}`);
  if (venue.seating_notes) lines.push(`Seating notes: ${venue.seating_notes}`);

  if (venue.amenities && venue.amenities.length > 0) {
    lines.push(`\nAmenities: ${venue.amenities.join(", ").replace(/_/g, " ")}`);
  }
  if (venue.parking_info) lines.push(`Parking: ${venue.parking_info}`);

  return lines.join("\n");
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

    const { venueId, allVenues } = await req.json();

    // Permission check:
    // - allVenues (bulk regen): admin only, since it touches every venue
    //   and costs real OpenAI usage across the whole catalog
    // - single venueId: allowed for admins OR that venue's own owner
    if (allVenues) {
      const { data: profile } = await userClient
        .from("profiles")
        .select("role")
        .eq("id", user.id)
        .single();
      if (profile?.role !== "admin") {
        return new Response(JSON.stringify({ error: "Forbidden" }), {
          status: 403,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
    } else if (venueId) {
      const { data: profile } = await userClient
        .from("profiles")
        .select("role")
        .eq("id", user.id)
        .single();

      const isAdmin = profile?.role === "admin";

      if (!isAdmin) {
        const { data: staffRow } = await userClient
          .from("venue_staff")
          .select("role")
          .eq("venue_id", venueId)
          .eq("user_id", user.id)
          .single();

        if (!staffRow || staffRow.role !== "owner") {
          return new Response(JSON.stringify({ error: "Forbidden" }), {
            status: 403,
            headers: { ...corsHeaders, "Content-Type": "application/json" },
          });
        }
      }
    } else {
      return new Response(
        JSON.stringify({ error: "Provide venueId or allVenues: true" }),
        {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      );
    }

    const openaiKey = Deno.env.get("OPENAI_API_KEY")!;
    const adminClient = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    );

    let venueIds: string[];
    if (allVenues) {
      const { data: ids } = await adminClient
        .from("venues")
        .select("id")
        .eq("is_active", true);
      venueIds = (ids ?? []).map((v: { id: string }) => v.id);
    } else {
      venueIds = [venueId];
    }

    const results: { venueId: string; status: string }[] = [];

    for (const id of venueIds) {
      try {
        const { data: venue } = await adminClient
          .from("venues")
          .select(
            `
            title, primary_category, price_tier, address_line, description,
            story, differentiator, atmosphere_description, specialization_text,
            dietary_notes, bar_program_description, capacity_estimate,
            reservation_policy, seating_notes, parking_info, amenities,
            avg_wait_time_minutes,
            regions(name)
          `,
          )
          .eq("id", id)
          .single();

        if (!venue) {
          results.push({ venueId: id, status: "venue not found" });
          continue;
        }

        const { data: cuisineRows } = await adminClient
          .from("venue_cuisines")
          .select("cuisines(name)")
          .eq("venue_id", id);
        const cuisines = (cuisineRows ?? [])
          .map(
            (r: { cuisines: { name: string } | { name: string }[] | null }) =>
              Array.isArray(r.cuisines)
                ? r.cuisines[0]?.name
                : r.cuisines?.name,
          )
          .filter(Boolean) as string[];

        const { data: tagRows } = await adminClient
          .from("venue_audience_tags")
          .select("tag")
          .eq("venue_id", id);
        const audienceTags = (tagRows ?? []).map((r: { tag: string }) => r.tag);

        const { data: dishes } = await adminClient
          .from("venue_dishes")
          .select("name, description, price, avg_prep_minutes")
          .eq("venue_id", id)
          .order("sort_order");

        const { data: seatingAreas } = await adminClient
          .from("venue_seating_areas")
          .select("area_type, description, approx_capacity")
          .eq("venue_id", id)
          .order("sort_order");

        const districtName = Array.isArray(venue.regions)
          ? venue.regions[0]?.name
          : (venue.regions as { name: string } | null)?.name;

        const documentText = compileVenueDocument({
          title: venue.title,
          primary_category: venue.primary_category,
          price_tier: venue.price_tier,
          address_line: venue.address_line,
          district_name: districtName ?? null,
          description: venue.description,
          story: venue.story,
          differentiator: venue.differentiator,
          atmosphere_description: venue.atmosphere_description,
          specialization_text: venue.specialization_text,
          dietary_notes: venue.dietary_notes,
          bar_program_description: venue.bar_program_description,
          capacity_estimate: venue.capacity_estimate,
          reservation_policy: venue.reservation_policy,
          seating_notes: venue.seating_notes,
          parking_info: venue.parking_info,
          amenities: venue.amenities,
          avg_wait_time_minutes: venue.avg_wait_time_minutes,
          cuisines,
          audience_tags: audienceTags,
          dishes: dishes ?? [],
          seating_areas: seatingAreas ?? [],
        });

        const embedding = await embedText(documentText, openaiKey);

        const { data: doc, error: docError } = await adminClient
          .from("documents")
          .upsert(
            {
              venue_id: id,
              doc_type: "venue_summary",
              original_text: documentText,
              original_language: "en",
            },
            { onConflict: "venue_id,doc_type" },
          )
          .select("id")
          .single();

        if (docError) throw docError;

        await adminClient
          .from("document_chunks")
          .delete()
          .eq("document_id", doc.id);
        const { error: chunkError } = await adminClient
          .from("document_chunks")
          .insert({
            document_id: doc.id,
            venue_id: id,
            chunk_index: 0,
            chunk_text: documentText,
            chunk_text_en: documentText,
            embedding,
            metadata: {},
          });
        if (chunkError) throw chunkError;

        results.push({ venueId: id, status: "success" });
      } catch (err) {
        results.push({ venueId: id, status: `error: ${String(err)}` });
      }
    }

    return new Response(JSON.stringify({ results }), {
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
