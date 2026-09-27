-- "How is Booki AI doing?" — the Bad / Fine / Great prompt the chat shows
-- above the composer once a conversation reaches its 3rd diner message.
-- One rating per conversation (a re-vote replaces it); the admin dashboard's
-- AI Metrics page reads the totals.

create table if not exists public.ai_chat_ratings (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  conversation_id uuid references public.chat_conversations (id) on delete set null,
  rating text not null check (rating in ('bad', 'fine', 'great')),
  -- How many messages the diner had sent when they rated.
  user_message_count integer
);

create unique index if not exists ai_chat_ratings_conversation_idx
  on public.ai_chat_ratings (conversation_id);
create index if not exists ai_chat_ratings_created_at_idx
  on public.ai_chat_ratings (created_at);

alter table public.ai_chat_ratings enable row level security;

drop policy if exists "Diners rate their own chats" on public.ai_chat_ratings;
create policy "Diners rate their own chats" on public.ai_chat_ratings
  for insert to authenticated
  with check (
    user_id = auth.uid()
    and exists (
      select 1 from public.chat_conversations c
      where c.id = conversation_id and c.user_id = auth.uid()
    )
  );

drop policy if exists "Diners change their own rating" on public.ai_chat_ratings;
create policy "Diners change their own rating" on public.ai_chat_ratings
  for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

drop policy if exists "Diners and admins read ratings" on public.ai_chat_ratings;
create policy "Diners and admins read ratings" on public.ai_chat_ratings
  for select to authenticated
  using (user_id = auth.uid() or public.is_admin());

grant select, insert, update on public.ai_chat_ratings to authenticated;
