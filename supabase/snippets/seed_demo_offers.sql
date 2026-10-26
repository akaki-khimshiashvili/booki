-- DEMO DATA: 12 test offers across active venues, for trying out the
-- Offers screen (diner app) and the partner dashboard's offers tab.
-- Run by hand (Supabase SQL editor or `supabase db query --linked -f`).
-- Deliberately NOT in migrations/.
--
-- Dates are relative to current_date so the mix stays the same whenever
-- this is run: most offers are live today, a few start later this week,
-- and one already ended (shows up in the partner dashboard's expired
-- section, hidden from get_offers). Spans respect venue_offers_max_span
-- (<= 6 days). No photos -- photo_path stays null.
--
-- Every row uses a fixed id (00000000-0000-4000-a000-0000000000NN) so
-- cleanup_demo_offers.sql can remove exactly these and nothing else.
-- Re-running is safe: existing demo rows are skipped.

begin;

insert into public.venue_offers (
  id, venue_id, title_en, description_en_html, title_ka, description_ka_html,
  start_date, end_date, start_time, end_time, created_by
)
select
  d.id::uuid, v.id, d.title_en, d.desc_en, d.title_ka, d.desc_ka,
  current_date + d.start_off, current_date + d.end_off,
  d.start_time::time, d.end_time::time, null
from (values
  ('00000000-0000-4000-a000-000000000001', 'Paul Saburtalo',
   '20% off all pastries', '<p>Every croissant, éclair and tart is <strong>20% off</strong> all week.</p>',
   '20% ფასდაკლება ყველა საკონდიტროზე', '<p>ყველა კრუასანი, ეკლერი და ტარტი <strong>20%-ით იაფია</strong> მთელი კვირა.</p>',
   0, 6, null, null),
  ('00000000-0000-4000-a000-000000000002', 'Canudos Bar',
   'Happy hour: 2-for-1 cocktails', '<p>Buy one cocktail, get the second free. Every evening <strong>19:00-21:00</strong>.</p>',
   'ბედნიერი საათი: 2 კოქტეილი 1-ის ფასად', '<p>იყიდე ერთი კოქტეილი, მეორე უფასოა. ყოველ საღამოს <strong>19:00-21:00</strong>.</p>',
   0, 5, '19:00', '21:00'),
  ('00000000-0000-4000-a000-000000000003', 'Oxygen Bar',
   'Late-night shots at half price', '<ul><li>All shots 50% off</li><li>Valid 22:00-02:00</li></ul>',
   'ღამის შოთები ნახევარ ფასად', '<ul><li>ყველა შოთი 50%-ით იაფია</li><li>მოქმედებს 22:00-02:00</li></ul>',
   -1, 4, '22:00', '02:00'),
  ('00000000-0000-4000-a000-000000000004', 'Cafe Canape',
   'Free dessert with any main', '<p>Order any main course and pick a dessert on the house.</p>',
   null, null,
   0, 3, null, null),
  ('00000000-0000-4000-a000-000000000005', 'St. Bunny',
   'Brunch combo for 25 GEL', '<p>Eggs Benedict, fresh juice and a flat white for <strong>25 GEL</strong>. Weekend mornings until noon.</p>',
   'ბრანჩის კომბო 25 ლარად', '<p>ბენედიქტის კვერცხი, ახალი წვენი და ფლეთ უაითი <strong>25 ლარად</strong>.</p>',
   1, 6, '09:00', '12:00'),
  ('00000000-0000-4000-a000-000000000006', 'Cafe Leila',
   null, null,
   'ჩაი და ტკბილეული უფასოდ', '<p>ნებისმიერ შეკვეთაზე ჩაი და ტკბილეული საჩუქრად.</p>',
   0, 2, null, null),
  ('00000000-0000-4000-a000-000000000007', 'Deniz',
   'Seafood platter for two -30%', '<p>Our signature seafood platter for two, <strong>30% off</strong> on weekdays.</p>',
   'ზღვის პროდუქტების დაფა ორისთვის -30%', '<p>ჩვენი ფირმენული დაფა ორისთვის, <strong>30%-ით იაფად</strong> სამუშაო დღეებში.</p>',
   0, 4, '12:00', '17:00'),
  ('00000000-0000-4000-a000-000000000008', 'Sushi Room',
   'All-you-can-eat sushi lunch', '<p>Unlimited rolls for <strong>39 GEL</strong> per person, lunchtime only.</p>',
   'შეუზღუდავი სუშის ლანჩი', '<p>შეუზღუდავი როლები <strong>39 ლარად</strong> ერთ ადამიანზე, მხოლოდ ლანჩზე.</p>',
   2, 6, '12:00', '15:00'),
  ('00000000-0000-4000-a000-000000000009', 'G.Vino Wine Bar',
   'Georgian wine tasting flight', '<p>Five natural Georgian wines with cheese pairing for <strong>35 GEL</strong>.</p>',
   'ქართული ღვინის დეგუსტაცია', '<p>ხუთი ნატურალური ქართული ღვინო ყველთან ერთად <strong>35 ლარად</strong>.</p>',
   0, 6, '18:00', '23:00'),
  ('00000000-0000-4000-a000-000000000010', 'Farina Tbilisi',
   'Second pizza 50% off', '<p>Order two pizzas and the cheaper one is half price.</p>',
   'მეორე პიცა 50%-ით იაფად', '<p>შეუკვეთე ორი პიცა და იაფი ნახევარ ფასად იქნება.</p>',
   0, 1, null, null),
  ('00000000-0000-4000-a000-000000000011', 'Falafel Box',
   'Student deal: wrap + drink 12 GEL', '<p>Show a student ID for a falafel wrap and a drink for <strong>12 GEL</strong>.</p>',
   null, null,
   3, 6, null, null),
  ('00000000-0000-4000-a000-000000000012', 'Mama Terra',
   'Vegan tasting menu -15%', '<p>Our seven-course vegan tasting menu, <strong>15% off</strong>. (Already ended -- tests the expired section.)</p>',
   'ვეგანური სადეგუსტაციო მენიუ -15%', '<p>შვიდკერძიანი ვეგანური მენიუ <strong>15%-ით იაფად</strong>.</p>',
   -8, -3, null, null)
) as d(id, venue_title, title_en, desc_en, title_ka, desc_ka, start_off, end_off, start_time, end_time)
join lateral (
  select id from public.venues
  where title = d.venue_title and is_active
  order by created_at
  limit 1
) v on true
on conflict (id) do nothing;

select o.title_en, o.title_ka, v.title as venue, o.start_date, o.end_date, o.start_time, o.end_time
from public.venue_offers o
join public.venues v on v.id = o.venue_id
where o.id::text like '00000000-0000-4000-a000-%'
order by o.id;

commit;
