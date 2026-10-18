import { accessToken, env, restGet, sendMessage } from "./live_client.ts";

interface SeatRow {
  venue_id: string;
  seat_type: string[] | null;
  capacity_min: number;
  capacity_max: number;
}

interface VenueRow {
  id: string;
  title: string;
  is_active: boolean;
}

function numberArgument(name: string, fallback: number): number {
  const prefix = `--${name}=`;
  const value = Deno.args.find((arg) => arg.startsWith(prefix))?.slice(
    prefix.length,
  );
  const parsed = Number(value);
  return Number.isInteger(parsed) && parsed > 0 ? parsed : fallback;
}

function randomGenerator(seed: number): () => number {
  let state = seed >>> 0;
  return () => {
    state ^= state << 13;
    state ^= state >>> 17;
    state ^= state << 5;
    return (state >>> 0) / 0x1_0000_0000;
  };
}

function futureTime(random: () => number): string {
  const tbilisi = new Date(Date.now() + 4 * 60 * 60_000);
  const nowMinutes = tbilisi.getUTCHours() * 60 + tbilisi.getUTCMinutes();
  const stepsAhead = 2 + Math.floor(random() * 8);
  const minutes = (Math.ceil(nowMinutes / 30) * 30 + stepsAhead * 30) %
    (24 * 60);
  const hour = String(Math.floor(minutes / 60)).padStart(2, "0");
  const minute = String(minutes % 60).padStart(2, "0");
  return `${hour}:${minute}`;
}

const englishSeat: Record<string, string> = {
  standard: "indoor",
  outdoor: "outdoor",
  window: "window",
  bar_counter: "bar-counter",
  private_room: "private-room",
  tv: "TV",
};

const georgianSeat: Record<string, string> = {
  standard: "შიდა",
  outdoor: "გარე",
  window: "ფანჯარასთან",
  bar_counter: "ბართან",
  private_room: "კერძო ოთახის",
  tv: "ტელევიზორთან",
};

const englishPrompts = [
  (venue: string, party: number, time: string, seat: string) =>
    `Please book a ${seat} table at ${venue} for ${party} people at ${time}.`,
  (venue: string, party: number, time: string, seat: string) =>
    `Can you check ${venue} for ${party} guests at ${time}? We want ${seat} seating.`,
  (venue: string, party: number, time: string, seat: string) =>
    `At ${venue}, find us a ${seat} table at ${time}. There are ${party} of us.`,
];

const georgianPrompts = [
  (venue: string, party: number, time: string, seat: string) =>
    `„${venue}“-ში ${party} კაცისთვის ${time}-ზე ${seat} მაგიდა დამიჯავშნე.`,
  (venue: string, party: number, time: string, seat: string) =>
    `შეგიძლიათ „${venue}“-ში ${time}-ზე მაგიდა შეამოწმოთ? ${party} ადამიანი ვართ და ${seat} ადგილი გვინდა.`,
  (venue: string, party: number, time: string, seat: string) =>
    `„${venue}“-ში ${seat} მაგიდა მინდა. ${party} კაცი ვიქნებით, დრო — ${time}.`,
];

if (import.meta.main) {
  const url = (env("BOOKI_SUPABASE_URL") ?? env("SUPABASE_URL"))?.replace(
    /\/$/,
    "",
  );
  const anonKey = env("BOOKI_SUPABASE_ANON_KEY") ?? env("SUPABASE_ANON_KEY");
  if (!url || !anonKey) {
    throw new Error("SUPABASE_URL and SUPABASE_ANON_KEY are required.");
  }
  const token = await accessToken(url, anonKey);
  const count = Math.min(numberArgument("count", 5), 20);
  const seed = numberArgument("seed", 20261003);
  const random = randomGenerator(seed);

  const seats = await restGet<SeatRow[]>(url, anonKey, token, "seats", {
    select: "venue_id,seat_type,capacity_min,capacity_max",
    is_bookable: "eq.true",
    status: "neq.out_of_service",
    limit: "500",
  });
  const venueIds = [...new Set(seats.map((seat) => seat.venue_id))];
  const venues = await restGet<VenueRow[]>(url, anonKey, token, "venues", {
    select: "id,title,is_active",
    id: `in.(${venueIds.join(",")})`,
    is_active: "eq.true",
  });
  const venueById = new Map(venues.map((venue) => [venue.id, venue]));
  const candidates = seats.filter((seat) =>
    venueById.has(seat.venue_id) && (seat.seat_type?.length ?? 0) > 0
  );
  if (candidates.length === 0) {
    throw new Error("No active venues with typed bookable seats found.");
  }

  let failures = 0;
  console.log(`\nRANDOMIZED BOOKING EXTRACTION — seed ${seed}\n`);
  for (let index = 0; index < count; index++) {
    const seat = candidates[Math.floor(random() * candidates.length)];
    const venue = venueById.get(seat.venue_id)!;
    const seatType =
      seat.seat_type![Math.floor(random() * seat.seat_type!.length)];
    const maxParty = Math.min(seat.capacity_max, 12);
    const partySize = seat.capacity_min +
      Math.floor(random() * Math.max(1, maxParty - seat.capacity_min + 1));
    const time = futureTime(random);
    const georgian = index % 2 === 1;
    const prompts = georgian ? georgianPrompts : englishPrompts;
    const prompt = prompts[Math.floor(random() * prompts.length)];
    const seatLabel = georgian
      ? georgianSeat[seatType] ?? seatType
      : englishSeat[seatType] ?? seatType;
    const message = prompt(venue.title, partySize, time, seatLabel);

    try {
      const response = await sendMessage(url, anonKey, token, {
        message,
        languageCode: georgian ? "ka" : "en",
      });
      const tool = response.toolCalls?.find((call) =>
        call.name === "check_seat_availability"
      );
      const draft = response.bookingDraft;
      const languageOk = georgian
        ? /[\u10A0-\u10FF]/u.test(response.reply)
        : /[A-Za-z]/u.test(response.reply) &&
          !/^[\u10A0-\u10FF\s.,!?„“()-]+$/u.test(response.reply);
      const passed = Boolean(
        tool && languageOk && draft?.partySize === partySize &&
          draft.time === time &&
          draft.seatPreference === seatType &&
          (response.suggestedSeat || response.seatMap),
      );
      if (!passed) failures++;
      console.log(`${passed ? "PASS" : "FAIL"} ${index + 1}. ${message}`);
      if (!passed) {
        console.log(
          `  tool=${JSON.stringify(tool?.args ?? null)} draft=${
            JSON.stringify(draft)
          } seat=${Boolean(response.suggestedSeat)} map=${
            Boolean(response.seatMap)
          } language=${languageOk}`,
        );
      }
    } catch (error) {
      failures++;
      console.log(`ERROR ${index + 1}. ${message}`);
      console.log(
        `  ${error instanceof Error ? error.message : String(error)}`,
      );
    }
  }
  console.log(
    `\nQuality gate: ${failures === 0 ? "PASS" : "FAIL"} (${
      count - failures
    }/${count})`,
  );
  if (failures > 0) Deno.exitCode = 1;
}
