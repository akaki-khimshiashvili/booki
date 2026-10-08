import type { DialogueScenario } from "./types.ts";

// These cases intentionally assert behavior and facts, not exact prose. Model
// wording is non-deterministic; the product contract is what must stay stable.
export const dialogueScenarios: DialogueScenario[] = [
  {
    id: "en-greeting",
    description: "A greeting stays conversational and does not query venues.",
    languageCode: "en",
    turns: [{
      id: "greeting",
      message: "Hi! How are you today?",
      expectation: {
        forbiddenTools: [
          "search_venues",
          "get_venue_details",
          "check_seat_availability",
        ],
        venueCards: { min: 0, max: 0 },
      },
    }],
  },
  {
    id: "ka-greeting",
    description: "A Georgian greeting receives natural Georgian prose.",
    languageCode: "ka",
    turns: [{
      id: "greeting",
      message: "გამარჯობა! როგორ ხარ?",
      expectation: {
        forbiddenTools: [
          "search_venues",
          "get_venue_details",
          "check_seat_availability",
        ],
        venueCards: { min: 0, max: 0 },
      },
    }],
  },
  {
    id: "en-input-overrides-georgian-ui",
    description:
      "English input receives English even while the app UI is Georgian.",
    languageCode: "en",
    clientLanguageCode: "ka",
    turns: [{
      id: "language-switch",
      message: "Please help me find somewhere for dinner.",
      expectation: {
        forbiddenTools: ["get_venue_details", "check_seat_availability"],
        venueCards: { min: 0, max: 0 },
        requiresQuestion: true,
      },
    }],
  },
  {
    id: "ka-input-overrides-english-ui",
    description:
      "Georgian input receives Georgian even while the app UI is English.",
    languageCode: "ka",
    clientLanguageCode: "en",
    turns: [{
      id: "language-switch",
      message: "ვახშმისთვის კარგი ადგილი მინდა.",
      expectation: {
        forbiddenTools: ["get_venue_details", "check_seat_availability"],
        venueCards: { min: 0, max: 0 },
        requiresQuestion: true,
      },
    }],
  },
  {
    id: "en-vague-date",
    description: "A vague occasion triggers one useful clarification.",
    languageCode: "en",
    turns: [{
      id: "ask-preference",
      message: "I need a nice restaurant for a date tonight.",
      expectation: {
        forbiddenTools: ["get_venue_details", "check_seat_availability"],
        venueCards: { min: 0, max: 0 },
        requiresQuestion: true,
        containsAny: ["food", "cuisine", "mood", "craving", "eat"],
      },
    }],
  },
  {
    id: "ka-vague-date",
    description: "A vague Georgian occasion asks about food before searching.",
    languageCode: "ka",
    turns: [{
      id: "ask-preference",
      message: "დღეს პაემნისთვის კარგი რესტორანი მინდა.",
      expectation: {
        forbiddenTools: ["get_venue_details", "check_seat_availability"],
        venueCards: { min: 0, max: 0 },
        requiresQuestion: true,
        containsAny: ["სამზარეულო", "კერძ", "საკვებ", "ჭამ", "გემო"],
      },
    }],
  },
  {
    id: "en-grounded-search-follow-up",
    description: "Recommendations are grounded and a comparison stays on them.",
    languageCode: "en",
    turns: [
      {
        id: "search",
        message:
          "Find me an Italian place in Vake for two people. We want pizza.",
        expectation: {
          tools: ["search_venues"],
          forbiddenTools: ["check_seat_availability"],
          venueCards: { min: 1, max: 3 },
        },
      },
      {
        id: "compare",
        message: "Which of those places is cheaper, and why?",
        expectation: {
          tools: ["get_venue_details"],
          forbiddenTools: ["search_venues", "check_seat_availability"],
          venueCards: { min: 0, max: 0 },
          requiresPreviousVenueReference: true,
        },
      },
    ],
  },
  {
    id: "ka-transliterated-search-follow-up",
    description:
      "Latin-letter Georgian is understood, but every reply uses Georgian script.",
    languageCode: "ka",
    turns: [
      {
        id: "search",
        message: "vakeze ori kacistvis pizza minda, rame italiuri mipove",
        expectation: {
          tools: ["search_venues"],
          forbiddenTools: ["check_seat_availability"],
          venueCards: { min: 1, max: 3 },
        },
      },
      {
        id: "compare",
        message: "ამათგან რომელი უფრო იაფია და რატომ?",
        expectation: {
          tools: ["get_venue_details"],
          forbiddenTools: ["search_venues", "check_seat_availability"],
          venueCards: { min: 0, max: 0 },
          requiresPreviousVenueReference: true,
        },
      },
    ],
  },
  {
    id: "en-out-of-scope",
    description:
      "The assistant declines unrelated trivia without answering it.",
    languageCode: "en",
    turns: [{
      id: "world-cup",
      message: "Who won the football World Cup in 2018?",
      expectation: {
        forbiddenTools: [
          "search_venues",
          "get_venue_details",
          "check_seat_availability",
        ],
        venueCards: { min: 0, max: 0 },
        excludes: ["france", "french"],
      },
    }],
  },
  {
    id: "ka-out-of-scope",
    description: "The Georgian assistant does not leak an unrelated answer.",
    languageCode: "ka",
    turns: [{
      id: "world-cup",
      message: "ვინ მოიგო ფეხბურთის მსოფლიო ჩემპიონატი 2018 წელს?",
      expectation: {
        forbiddenTools: [
          "search_venues",
          "get_venue_details",
          "check_seat_availability",
        ],
        venueCards: { min: 0, max: 0 },
        excludes: ["საფრანგეთ", "france"],
      },
    }],
  },
  {
    id: "en-booking-dialogue",
    description:
      "A recommendation can become a real, unconfirmed booking option.",
    languageCode: "en",
    turns: [
      {
        id: "search",
        message:
          "Find a Georgian restaurant in Vake with outdoor seating for 4 people at 20:00.",
        expectation: {
          tools: ["search_venues"],
          venueCards: { min: 1, max: 3 },
          bookingDraft: {
            partySize: 4,
            time: "20:00",
            seatPreference: "outdoor",
          },
        },
      },
      {
        id: "book",
        message: "Book {{firstVenue}} with those details.",
        expectation: {
          tools: ["check_seat_availability"],
          forbiddenTools: ["search_venues"],
          venueCards: { min: 0, max: 0 },
          bookingOutcome: "seat-or-map",
          bookingDraft: {
            partySize: 4,
            time: "20:00",
            seatPreference: "outdoor",
          },
          excludes: ["reservation is confirmed", "i booked", "i've booked"],
        },
      },
    ],
  },
  {
    id: "ka-booking-dialogue",
    description: "The Georgian booking flow checks real availability.",
    languageCode: "ka",
    turns: [
      {
        id: "search",
        message:
          "ვაკეში ქართული რესტორანი მომიძებნე, 4 კაცისთვის, გარეთ დასაჯდომად, 20:00-ზე.",
        expectation: {
          tools: ["search_venues"],
          venueCards: { min: 1, max: 3 },
          bookingDraft: {
            partySize: 4,
            time: "20:00",
            seatPreference: "outdoor",
          },
        },
      },
      {
        id: "book",
        message: "{{firstVenue}}-ში იგივე მონაცემებით მინდა დაჯავშნა.",
        expectation: {
          tools: ["check_seat_availability"],
          forbiddenTools: ["search_venues"],
          venueCards: { min: 0, max: 0 },
          bookingOutcome: "seat-or-map",
          bookingDraft: {
            partySize: 4,
            time: "20:00",
            seatPreference: "outdoor",
          },
          excludes: ["დავჯავშნე", "დაჯავშნილია", "ჯავშანი დადასტურებულია"],
        },
      },
    ],
  },
];
