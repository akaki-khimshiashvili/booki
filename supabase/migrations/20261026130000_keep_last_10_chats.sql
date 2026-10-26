-- Each diner keeps only their 10 most recently used AI chats. Older ones
-- are archived, not deleted: the conversation disappears for the diner
-- (RLS below hides it and its messages), and its title and every
-- message's text are erased, but the rows themselves stay. The partner
-- "AI appearances" numbers, the venue visibility log and the admin AI
-- stats are all counted from chat_messages (role, created_at,
-- recommended_venue_ids, plus the conversation's user_id) -- deleting
-- the rows outright would quietly rewrite that history downward.
--
-- "Most recently used" = updated_at, which ai-chat bumps on every reply,
-- so continuing an old chat moves it back to the top. The cut happens
-- when a new conversation is created -- the only moment a diner can go
-- from 10 to 11.

alter table public.chat_conversations add column archived_at timestamptz;

-- Neither table had an index on the column every chat read filters by:
-- the history list (user_id), a conversation's messages and ai-chat's
-- per-reply history load (conversation_id) were all full table scans.
create index chat_conversations_user_active_idx
  on public.chat_conversations (user_id, updated_at desc)
  where archived_at is null;

create index chat_messages_conversation_id_idx
  on public.chat_messages (conversation_id, created_at);

create or replace function public.archive_old_chat_conversations(p_user_id uuid)
returns void
language sql
security definer
set search_path = public
as $$
  with old as (
    select id
    from public.chat_conversations
    where user_id = p_user_id and archived_at is null
    order by updated_at desc, created_at desc, id
    offset 10
  ),
  archived as (
    update public.chat_conversations c
    set archived_at = now(), title = ''
    from old
    where c.id = old.id
    returning c.id
  )
  update public.chat_messages m
  set content = ''
  from archived
  where m.conversation_id = archived.id;
$$;

revoke all on function public.archive_old_chat_conversations(uuid) from public, anon, authenticated;

create or replace function public.archive_old_chat_conversations_trigger()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.archive_old_chat_conversations(new.user_id);
  return null;
end;
$$;

create trigger chat_conversations_keep_last_10
  after insert on public.chat_conversations
  for each row execute function public.archive_old_chat_conversations_trigger();

-- Diners only ever see their live conversations. Updates are limited to
-- live ones too, so an archived chat can't be un-archived from the app
-- (its text is gone anyway -- it would come back as empty bubbles).
drop policy if exists "Users can view their own conversations" on public.chat_conversations;
create policy "Users can view their own conversations"
  on public.chat_conversations for select
  using (auth.uid() = user_id and archived_at is null);

drop policy if exists "Users can update their own conversations" on public.chat_conversations;
create policy "Users can update their own conversations"
  on public.chat_conversations for update
  using (auth.uid() = user_id and archived_at is null)
  with check (auth.uid() = user_id and archived_at is null);

drop policy if exists "Users can view messages in their own conversations" on public.chat_messages;
create policy "Users can view messages in their own conversations"
  on public.chat_messages for select
  using (
    exists (
      select 1 from public.chat_conversations c
      where c.id = chat_messages.conversation_id
        and c.user_id = auth.uid()
        and c.archived_at is null
    )
  );

-- Trim everyone who's already past 10.
select public.archive_old_chat_conversations(user_id)
from (select distinct user_id from public.chat_conversations) u;
