export type LanguageCode = "en" | "ka";

export type ToolName =
  | "search_venues"
  | "get_venue_details"
  | "check_seat_availability";

export interface TurnExpectation {
  tools?: ToolName[];
  forbiddenTools?: ToolName[];
  venueCards?: { min: number; max?: number };
  containsAny?: string[];
  excludes?: string[];
  requiresQuestion?: boolean;
  requiresPreviousVenueReference?: boolean;
  bookingOutcome?: "none" | "seat-or-map";
  bookingDraft?: {
    partySize?: number;
    time?: string;
    seatPreference?: string;
  };
}

export interface DialogueTurn {
  id: string;
  message: string;
  expectation: TurnExpectation;
}

export interface DialogueScenario {
  id: string;
  description: string;
  /// Expected reply language. [clientLanguageCode] may deliberately differ
  /// to prove that the latest user message wins over the app UI locale.
  languageCode: LanguageCode;
  clientLanguageCode?: LanguageCode;
  turns: DialogueTurn[];
}

export interface ToolCall {
  name: string;
  args?: Record<string, unknown>;
}

export interface RecommendedVenue {
  id: string;
  title: string;
  coverImagePath?: string | null;
  latitude?: number | null;
  longitude?: number | null;
}

export interface ChatResponse {
  conversationId: string;
  reply: string;
  recommendedVenueIds: string[];
  recommendedVenues: RecommendedVenue[];
  suggestedSeat?: Record<string, unknown> | null;
  seatMap?: Record<string, unknown> | null;
  bookingDraft?: {
    partySize?: number;
    time?: string;
    seatPreference?: string;
  } | null;
  toolCalls?: ToolCall[];
  timings?: Record<string, number>;
}

export interface DatabaseVenue {
  id: string;
  title: string;
  is_active?: boolean;
  menuPrices?: number[];
}

export interface EvaluationContext {
  previousRecommendedVenues: RecommendedVenue[];
  databaseVenues?: DatabaseVenue[];
}

export interface EvaluationCheck {
  category: "contract" | "language" | "workflow" | "grounding" | "style";
  name: string;
  passed: boolean;
  weight: number;
  detail: string;
}

export interface TurnEvaluation {
  score: number;
  checks: EvaluationCheck[];
}
