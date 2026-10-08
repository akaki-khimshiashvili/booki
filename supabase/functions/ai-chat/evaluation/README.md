# Booki AI dialogue evaluation

This suite tests the chatbot as a conversation, in both English and Georgian. It
deliberately avoids exact reply matching because language-model wording can
change while still being correct.

The test corpus covers:

- greetings without unnecessary database searches;
- clarification before vague recommendations;
- database-backed venue recommendations;
- follow-up comparisons that stay on previously shown venues;
- Latin-letter Georgian input with Georgian-script output;
- English/Georgian input overriding a different app UI language;
- refusal of unrelated questions;
- multi-turn availability/booking checks without falsely claiming a booking is
  complete;
- party size, time, and seating preference preserved for booking-form prefill.

## Fast offline tests

These test the evaluation rules and do not call Supabase or OpenAI:

```sh
deno test supabase/functions/ai-chat/evaluation/evaluator_test.ts
```

## Live chatbot evaluation

Use a dedicated test account that already exists in the same Supabase project as
the deployed `ai-chat` function. Never commit its credentials.

The email and password below must belong to a real, confirmed email/password
user in this Supabase project. The example values are placeholders and will not
work. To avoid putting the password in shell history, enter both values through
hidden terminal prompts:

```sh
read "BOOKI_TEST_EMAIL?Booki test email: "
read -s "BOOKI_TEST_PASSWORD?Booki test password: "
echo
export BOOKI_TEST_EMAIL BOOKI_TEST_PASSWORD

deno run --allow-env --allow-net --env-file=.env \
  supabase/functions/ai-chat/evaluation/run_live.ts
```

To run only one scenario and reduce paid model calls:

```sh
deno run --allow-env --allow-net --env-file=.env \
  supabase/functions/ai-chat/evaluation/run_live.ts \
  --scenario=ka-transliterated-search-follow-up
```

Remove the credentials from the current shell when finished:

```sh
unset BOOKI_TEST_EMAIL BOOKI_TEST_PASSWORD
```

Alternatively provide a current user JWT as `BOOKI_TEST_ACCESS_TOKEN` instead of
an email and password.

The live report prints every user message and reply, per-turn contract coverage,
and failed checks. The percentage is **not** a measure of how well the model
understands language. It is the weighted percentage of explicit checks that
passed, such as language script, required/forbidden tool usage, booking prefill,
conversation continuity, response/card consistency, and each card's ID, title,
and active status against Supabase. One critical failure makes the quality gate
fail even when the percentage remains high.

Read the printed transcript as a final human language review: grammar, tone, and
whether a recommendation feels helpful are subjective and should not be hidden
behind a fragile regex score.

## Randomized real-data booking checks

This runner samples active restaurants and bookable seats from Supabase, then
generates deterministic random party sizes, times, and seating preferences. It
alternates English and Georgian and verifies that the availability tool and the
booking-form draft preserve the exact request. It does not insert or modify
production restaurant data.

```sh
deno run --allow-env --allow-net --env-file=.env \
  supabase/functions/ai-chat/evaluation/run_random_bookings.ts \
  --count=10 --seed=20261003
```

Change the seed to exercise a different reproducible sample. A failure prints
the requested values and the returned tool/draft values so the mismatch can be
diagnosed rather than hidden in an average score.
