-- Fill in every venue's average cost per customer from its price tier,
-- where it has none saved yet. The app now shows, filters and sorts by
-- avg_cost_per_customer_min / _max (Venue.costRange) instead of the tier.
--
-- Ranges in GEL, matching lib/core/utils/price_tiers.dart (upscale stops
-- at 75 so the filter's "under 75" / "75+" split lines up with it):
--   budget 10–25, moderate 25–50, upscale 50–75, luxury 75–120.
--
-- Venues that already have a cost keep it, and running this again changes
-- nothing. Venues without a tier stay empty.
update public.venues as v
set
  avg_cost_per_customer_min = t.min_cost,
  avg_cost_per_customer_max = t.max_cost
from (
  values
    ('budget', 10, 25),
    ('moderate', 25, 50),
    ('upscale', 50, 75),
    ('luxury', 75, 120)
) as t (tier, min_cost, max_cost)
where v.price_tier::text = t.tier
  and v.avg_cost_per_customer_min is null
  and v.avg_cost_per_customer_max is null;
