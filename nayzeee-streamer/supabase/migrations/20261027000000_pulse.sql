-- =================================================================================================
-- Pulse (nayzeee-streamer) — Supabase database: tables, seeds, helpers and one plpgsql function per
-- gateway action (docs/ARCHITECTURE.md §2 and §3).
--
-- INSTALL
--   Option A (Supabase CLI):  supabase link --project-ref <ref>
--                             supabase db push
--   Option B (dashboard):     open SQL Editor, paste this whole file, Run.
--   The file is idempotent: running it again upgrades every function and keeps all data.
--   Then deploy the gateway:  supabase functions deploy pulse-api --no-verify-jwt
--                             supabase secrets set LIVEKIT_URL=wss://... LIVEKIT_API_KEY=... LIVEKIT_API_SECRET=...
--
-- REGISTER A FIVEM SERVER (SQL Editor). The key is shown ONCE; only its sha256 is stored.
--   select pulse_register_server('nzrp', 'NayZeee RP', 'NZRP');
--   select pulse_register_server('hub', 'Pulse Hub', 'HUB', '#08afa2', true);   -- network admin server
--   Put the returned pk_... key in that server's server.cfg:   set pulse_server_key "pk_..."   (never setr)
--   Running pulse_register_server again for the same slug rotates the key (the old one stops working
--   within 60 s, the gateway's key cache) and updates name, tag, color and network admin.
--   Disable a server:           update pulse_servers set active = false where slug = 'nzrp';
--   Untrusted earnings source:  update pulse_servers set trusted = false where slug = 'nzrp';
--   Tune the network:           update pulse_settings set value = value || '{"minCheer": 25}' where key = 'network';
--
-- OPTIONAL pg_cron (Database → Extensions → pg_cron). The gateway already sweeps on every live.poll;
-- the cron job only matters when no game server is polling. Rooms of streams it ends are closed by
-- LiveKit's empty timeout instead of an explicit DeleteRoom.
--   create extension if not exists pg_cron;
--   select cron.schedule('pulse-sweep', '* * * * *', $cron$ select public.pulse_sweep(); $cron$);
--   -- remove it again:  select cron.unschedule('pulse-sweep');
--
-- CONVENTIONS
--   * Tables pulse_*, RLS on with no policies; only service_role (the gateway) has privileges.
--   * No extensions: gen_random_uuid(), sha256(bytea) and regular expressions are core Postgres.
--   * Every action a.b is pulse_act_a_b(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb,
--     returning { ok, data, fx? } or { ok:false, error, message, ...extra }. Guard failures raise
--     exception '<code>' (SQLSTATE P0001, detail = message): the gateway maps them to app errors and
--     the whole call is rolled back.
--   * Every Sparks / earnings balance change goes through pulse_ledger_apply(), so
--     pulse_accounts.sparks = sum(pulse_ledger.sparks) and .earnings = sum(pulse_ledger.earnings).
-- =================================================================================================

set client_min_messages = warning;

-- -------------------------------------------------------------------------------------------------
-- Tables
-- -------------------------------------------------------------------------------------------------

create table if not exists public.pulse_servers (
  id            uuid primary key default gen_random_uuid(),
  slug          text not null,
  name          text not null,
  tag           text not null,
  color         text not null default '#08afa2',
  key_hash      text not null,
  trusted       boolean not null default true,
  network_admin boolean not null default false,
  active        boolean not null default true,
  created_at    timestamptz not null default now(),
  last_seen     timestamptz,
  constraint pulse_servers_slug_key unique (slug),
  constraint pulse_servers_key_hash_key unique (key_hash),
  constraint pulse_servers_slug_check check (slug ~ '^[a-z0-9][a-z0-9_-]{0,39}$'),
  constraint pulse_servers_name_check check (char_length(name) between 1 and 64),
  constraint pulse_servers_tag_check check (char_length(tag) between 2 and 6),
  constraint pulse_servers_color_check check (color ~ '^#[0-9a-f]{6}$'),
  constraint pulse_servers_key_hash_check check (key_hash ~ '^[0-9a-f]{64}$')
);

create table if not exists public.pulse_settings (
  key        text primary key,
  value      jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  constraint pulse_settings_value_check check (jsonb_typeof(value) = 'object')
);

create table if not exists public.pulse_accounts (
  id                uuid primary key default gen_random_uuid(),
  server_id         uuid not null references public.pulse_servers (id) on delete cascade,
  ref               text not null,
  handle            text not null,
  display_name      text not null,
  avatar_url        text,
  banner_url        text,
  bio               text not null default '',
  accent            text not null default '#08afa2',
  socials           jsonb not null default '{}'::jsonb,
  panels            jsonb not null default '[]'::jsonb,
  schedule          jsonb not null default '[]'::jsonb,
  tags              text[] not null default '{}'::text[],
  language          text not null default 'en',
  mature            boolean not null default false,
  verified          boolean not null default false,
  partner           boolean not null default false,
  points_name       text not null default 'Charge',
  points_icon       text not null default 'bolt',
  chat_settings     jsonb not null default
    '{"slowMode":0,"followersOnly":-1,"subsOnly":false,"emoteOnly":false,"linksAllowed":false,"bannedWords":[]}'::jsonb,
  sub_badges        jsonb not null default
    '{"1":{"name":"Tier 1","icon":"star","color":"#08afa2"},"2":{"name":"Tier 2","icon":"gem","color":"#e5a50a"},"3":{"name":"Tier 3","icon":"crown","color":"#e5484d"}}'::jsonb,
  goals             jsonb not null default '[]'::jsonb,
  notifications_on  boolean not null default true,
  sparks            bigint not null default 0,
  earnings          bigint not null default 0,
  lifetime_earnings bigint not null default 0,
  followers_count   integer not null default 0,
  subs_count        integer not null default 0,
  total_streams     integer not null default 0,
  total_minutes     bigint not null default 0,
  last_live_at      timestamptz,
  handle_changed_at timestamptz,
  banned            boolean not null default false,
  ban_reason        text,
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now(),
  constraint pulse_accounts_server_ref_key unique (server_id, ref),
  constraint pulse_accounts_ref_check check (char_length(ref) between 3 and 128),
  constraint pulse_accounts_handle_check check (handle ~ '^[A-Za-z0-9_]{3,20}$'),
  constraint pulse_accounts_name_check check (char_length(display_name) between 1 and 64),
  constraint pulse_accounts_bio_check check (char_length(bio) <= 400),
  constraint pulse_accounts_accent_check check (accent ~ '^#[0-9a-f]{6}$'),
  constraint pulse_accounts_language_check check (language ~ '^[a-z]{2,3}(-[a-z0-9]{2,8})?$'),
  constraint pulse_accounts_points_name_check check (char_length(points_name) between 1 and 24),
  constraint pulse_accounts_points_icon_check check (points_icon ~ '^[a-z0-9][a-z0-9-]{0,39}$'),
  constraint pulse_accounts_json_check check (
    jsonb_typeof(socials) = 'object' and jsonb_typeof(panels) = 'array' and jsonb_typeof(schedule) = 'array'
    and jsonb_typeof(chat_settings) = 'object' and jsonb_typeof(sub_badges) = 'object' and jsonb_typeof(goals) = 'array'),
  constraint pulse_accounts_tags_check check (coalesce(array_length(tags, 1), 0) <= 10),
  constraint pulse_accounts_sparks_check check (sparks >= 0),
  constraint pulse_accounts_earnings_check check (earnings >= 0),
  constraint pulse_accounts_lifetime_check check (lifetime_earnings >= 0),
  constraint pulse_accounts_counts_check check (
    followers_count >= 0 and subs_count >= 0 and total_streams >= 0 and total_minutes >= 0)
);
create unique index if not exists pulse_accounts_handle_lower_key on public.pulse_accounts (lower(handle));
create index if not exists pulse_accounts_server_idx on public.pulse_accounts (server_id);
create index if not exists pulse_accounts_followers_idx on public.pulse_accounts (followers_count desc, id);
create index if not exists pulse_accounts_name_lower_idx on public.pulse_accounts (lower(display_name));

create table if not exists public.pulse_follows (
  follower_id uuid not null references public.pulse_accounts (id) on delete cascade,
  channel_id  uuid not null references public.pulse_accounts (id) on delete cascade,
  notify      boolean not null default true,
  created_at  timestamptz not null default now(),
  primary key (follower_id, channel_id),
  constraint pulse_follows_self_check check (follower_id <> channel_id)
);
create index if not exists pulse_follows_channel_idx on public.pulse_follows (channel_id, created_at desc);

create table if not exists public.pulse_subs (
  id            uuid primary key default gen_random_uuid(),
  subscriber_id uuid not null references public.pulse_accounts (id) on delete cascade,
  channel_id    uuid not null references public.pulse_accounts (id) on delete cascade,
  tier          smallint not null,
  months        integer not null default 1,
  streak        integer not null default 1,
  started_at    timestamptz not null default now(),
  expires_at    timestamptz not null,
  auto_renew    boolean not null default true,
  gifted_by     uuid references public.pulse_accounts (id) on delete set null,
  founder       boolean not null default false,
  ended_at      timestamptz,
  updated_at    timestamptz not null default now(),
  constraint pulse_subs_subscriber_channel_key unique (subscriber_id, channel_id),
  constraint pulse_subs_self_check check (subscriber_id <> channel_id),
  constraint pulse_subs_tier_check check (tier between 1 and 3),
  constraint pulse_subs_months_check check (months >= 1 and streak >= 1 and streak <= months)
);
create index if not exists pulse_subs_channel_idx on public.pulse_subs (channel_id, expires_at desc);
create index if not exists pulse_subs_due_idx on public.pulse_subs (expires_at) where ended_at is null;
create index if not exists pulse_subs_gifted_by_idx on public.pulse_subs (gifted_by) where gifted_by is not null;

create table if not exists public.pulse_ledger (
  id              bigserial primary key,
  account_id      uuid not null references public.pulse_accounts (id) on delete cascade,
  kind            text not null,
  sparks          bigint not null default 0,
  earnings        bigint not null default 0,
  money           numeric(16, 2),
  server_id       uuid references public.pulse_servers (id) on delete set null,
  counterparty_id uuid references public.pulse_accounts (id) on delete set null,
  ref             text,
  note            text,
  created_at      timestamptz not null default now(),
  constraint pulse_ledger_kind_check check (kind in ('purchase', 'card', 'admin', 'cheer', 'cheer_earn', 'sub', 'sub_earn',
    'gift', 'gift_earn', 'renew', 'renew_earn', 'cashout', 'cashout_refund')),
  constraint pulse_ledger_change_check check (sparks <> 0 or earnings <> 0),
  constraint pulse_ledger_note_check check (note is null or char_length(note) <= 200)
);
create index if not exists pulse_ledger_account_idx on public.pulse_ledger (account_id, id desc);
create index if not exists pulse_ledger_account_kind_idx on public.pulse_ledger (account_id, kind, server_id);
create index if not exists pulse_ledger_counterparty_idx on public.pulse_ledger (counterparty_id, account_id, created_at)
  where counterparty_id is not null;
create unique index if not exists pulse_ledger_refund_once_key on public.pulse_ledger (ref) where kind = 'cashout_refund';

create table if not exists public.pulse_streams (
  id             uuid primary key default gen_random_uuid(),
  channel_id     uuid not null references public.pulse_accounts (id) on delete cascade,
  server_id      uuid not null references public.pulse_servers (id) on delete cascade,
  room           text generated always as ('pulse_' || id::text) stored,
  title          text not null,
  category       text not null,
  tags           text[] not null default '{}'::text[],
  language       text not null default 'en',
  mature         boolean not null default false,
  scene          text not null default 'gameplay',
  vertical       boolean not null default false,
  quality        jsonb not null default '{}'::jsonb,
  mic_tier       smallint not null default 0,
  health         jsonb,
  status         text not null default 'live',
  started_at     timestamptz not null default now(),
  ended_at       timestamptz,
  last_heartbeat timestamptz not null default now(),
  viewers        integer not null default 0,
  peak_viewers   integer not null default 0,
  viewer_sum     bigint not null default 0,
  viewer_samples integer not null default 0,
  thumbnail_url  text,
  new_followers  integer not null default 0,
  new_subs       integer not null default 0,
  sparks         bigint not null default 0,
  chat_messages  integer not null default 0,
  chatters       integer not null default 0,
  end_reason     text,
  constraint pulse_streams_room_key unique (room),
  constraint pulse_streams_title_check check (char_length(title) between 1 and 120),
  constraint pulse_streams_scene_check check (scene in ('gameplay', 'tripod', 'handheld', 'phone', 'orbit')),
  constraint pulse_streams_status_check check (status in ('live', 'ended')),
  constraint pulse_streams_ended_check check ((status = 'live') = (ended_at is null)),
  constraint pulse_streams_mic_check check (mic_tier between 0 and 3),
  constraint pulse_streams_counts_check check (viewers >= 0 and peak_viewers >= 0 and viewer_sum >= 0
    and viewer_samples >= 0 and new_followers >= 0 and new_subs >= 0 and sparks >= 0 and chat_messages >= 0 and chatters >= 0)
);
create unique index if not exists pulse_streams_one_live_key on public.pulse_streams (channel_id) where status = 'live';
create index if not exists pulse_streams_live_idx on public.pulse_streams (viewers desc, started_at desc) where status = 'live';
create index if not exists pulse_streams_channel_idx on public.pulse_streams (channel_id, started_at desc);
create index if not exists pulse_streams_server_idx on public.pulse_streams (server_id) where status = 'live';

create table if not exists public.pulse_chat (
  id         bigserial primary key,
  channel_id uuid not null references public.pulse_accounts (id) on delete cascade,
  stream_id  uuid references public.pulse_streams (id) on delete set null,
  sender_id  uuid references public.pulse_accounts (id) on delete set null,
  server_id  uuid references public.pulse_servers (id) on delete set null,
  kind       text not null default 'chat',
  body       text not null default '',
  amount     bigint,
  meta       jsonb,
  deleted    boolean not null default false,
  created_at timestamptz not null default now(),
  constraint pulse_chat_kind_check check (kind in ('chat', 'system', 'sparks', 'sub', 'gift', 'redeem', 'raid', 'follow')),
  constraint pulse_chat_body_check check (char_length(body) <= 1000)
);
create index if not exists pulse_chat_channel_idx on public.pulse_chat (channel_id, id desc);
create index if not exists pulse_chat_sender_idx on public.pulse_chat (channel_id, sender_id, id desc);
create index if not exists pulse_chat_stream_idx on public.pulse_chat (stream_id, sender_id);
create index if not exists pulse_chat_recent_idx on public.pulse_chat (channel_id, created_at);

create table if not exists public.pulse_bans (
  channel_id uuid not null references public.pulse_accounts (id) on delete cascade,
  account_id uuid not null references public.pulse_accounts (id) on delete cascade,
  until      timestamptz,
  reason     text,
  by_id      uuid references public.pulse_accounts (id) on delete set null,
  created_at timestamptz not null default now(),
  primary key (channel_id, account_id),
  constraint pulse_bans_self_check check (channel_id <> account_id),
  constraint pulse_bans_reason_check check (reason is null or char_length(reason) <= 200)
);
create index if not exists pulse_bans_account_idx on public.pulse_bans (account_id);

create table if not exists public.pulse_mods (
  channel_id uuid not null references public.pulse_accounts (id) on delete cascade,
  account_id uuid not null references public.pulse_accounts (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (channel_id, account_id),
  constraint pulse_mods_self_check check (channel_id <> account_id)
);
create index if not exists pulse_mods_account_idx on public.pulse_mods (account_id);

create table if not exists public.pulse_points (
  account_id    uuid not null references public.pulse_accounts (id) on delete cascade,
  channel_id    uuid not null references public.pulse_accounts (id) on delete cascade,
  points        bigint not null default 0,
  watch_minutes bigint not null default 0,
  follow_bonus  boolean not null default false,
  last_watch_at timestamptz,
  updated_at    timestamptz not null default now(),
  primary key (account_id, channel_id),
  constraint pulse_points_check check (points >= 0 and watch_minutes >= 0)
);
create index if not exists pulse_points_channel_recent_idx on public.pulse_points (channel_id, last_watch_at);

create table if not exists public.pulse_rewards (
  id             uuid primary key default gen_random_uuid(),
  channel_id     uuid not null references public.pulse_accounts (id) on delete cascade,
  title          text not null,
  cost           integer not null,
  prompt         text,
  color          text not null default '#08afa2',
  icon           text not null default 'star',
  cooldown       integer not null default 0,
  max_per_stream integer not null default 0,
  enabled        boolean not null default true,
  sort           integer not null default 0,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  constraint pulse_rewards_title_check check (char_length(title) between 1 and 60),
  constraint pulse_rewards_cost_check check (cost between 1 and 10000000),
  constraint pulse_rewards_prompt_check check (prompt is null or char_length(prompt) between 1 and 200),
  constraint pulse_rewards_color_check check (color ~ '^#[0-9a-f]{6}$'),
  constraint pulse_rewards_icon_check check (icon ~ '^[a-z0-9][a-z0-9-]{0,39}$'),
  constraint pulse_rewards_limits_check check (cooldown between 0 and 86400 and max_per_stream between 0 and 10000
    and sort between 0 and 1000)
);
create index if not exists pulse_rewards_channel_idx on public.pulse_rewards (channel_id, sort, cost);

create table if not exists public.pulse_redemptions (
  id           uuid primary key default gen_random_uuid(),
  reward_id    uuid references public.pulse_rewards (id) on delete set null,
  channel_id   uuid not null references public.pulse_accounts (id) on delete cascade,
  account_id   uuid not null references public.pulse_accounts (id) on delete cascade,
  stream_id    uuid references public.pulse_streams (id) on delete set null,
  reward_title text not null,
  reward_color text not null,
  reward_icon  text not null,
  cost         integer not null,
  input        text,
  status       text not null default 'pending',
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  constraint pulse_redemptions_status_check check (status in ('pending', 'done', 'refunded')),
  constraint pulse_redemptions_cost_check check (cost >= 1),
  constraint pulse_redemptions_input_check check (input is null or char_length(input) <= 200)
);
create index if not exists pulse_redemptions_channel_idx on public.pulse_redemptions (channel_id, status, created_at desc);
create index if not exists pulse_redemptions_reward_idx on public.pulse_redemptions (reward_id, created_at desc);
create index if not exists pulse_redemptions_stream_idx on public.pulse_redemptions (reward_id, stream_id);
create index if not exists pulse_redemptions_account_idx on public.pulse_redemptions (account_id);

create table if not exists public.pulse_polls (
  id         uuid primary key default gen_random_uuid(),
  channel_id uuid not null references public.pulse_accounts (id) on delete cascade,
  stream_id  uuid references public.pulse_streams (id) on delete set null,
  question   text not null,
  options    jsonb not null,
  status     text not null default 'open',
  ends_at    timestamptz not null,
  closed_at  timestamptz,
  created_at timestamptz not null default now(),
  constraint pulse_polls_question_check check (char_length(question) between 1 and 120),
  constraint pulse_polls_options_check check (jsonb_typeof(options) = 'array' and jsonb_array_length(options) between 2 and 5),
  constraint pulse_polls_status_check check (status in ('open', 'closed'))
);
create unique index if not exists pulse_polls_one_open_key on public.pulse_polls (channel_id) where status = 'open';
create index if not exists pulse_polls_channel_idx on public.pulse_polls (channel_id, created_at desc);
create index if not exists pulse_polls_due_idx on public.pulse_polls (ends_at) where status = 'open';

create table if not exists public.pulse_poll_votes (
  poll_id    uuid not null references public.pulse_polls (id) on delete cascade,
  account_id uuid not null references public.pulse_accounts (id) on delete cascade,
  option     smallint not null,
  created_at timestamptz not null default now(),
  primary key (poll_id, account_id),
  constraint pulse_poll_votes_option_check check (option between 0 and 4)
);
create index if not exists pulse_poll_votes_account_idx on public.pulse_poll_votes (account_id);

create table if not exists public.pulse_activity (
  id         bigserial primary key,
  channel_id uuid not null references public.pulse_accounts (id) on delete cascade,
  kind       text not null,
  actor_id   uuid references public.pulse_accounts (id) on delete set null,
  data       jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  constraint pulse_activity_kind_check check (kind in ('follow', 'sub', 'resub', 'gift', 'sparks', 'raid', 'redeem'))
);
create index if not exists pulse_activity_channel_idx on public.pulse_activity (channel_id, id desc);
create index if not exists pulse_activity_actor_idx on public.pulse_activity (actor_id);

create table if not exists public.pulse_reports (
  id                 uuid primary key default gen_random_uuid(),
  channel_id         uuid not null references public.pulse_accounts (id) on delete cascade,
  reporter_id        uuid references public.pulse_accounts (id) on delete set null,
  reporter_server_id uuid references public.pulse_servers (id) on delete set null,
  stream_id          uuid references public.pulse_streams (id) on delete set null,
  reason             text not null,
  details            text,
  status             text not null default 'open',
  handled_by         uuid references public.pulse_servers (id) on delete set null,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  constraint pulse_reports_reason_check check (reason in ('harassment', 'hate', 'nsfw', 'spam', 'cheating', 'other')),
  constraint pulse_reports_status_check check (status in ('open', 'reviewed', 'dismissed', 'actioned')),
  constraint pulse_reports_details_check check (details is null or char_length(details) <= 500)
);
create index if not exists pulse_reports_channel_idx on public.pulse_reports (channel_id, status);
create index if not exists pulse_reports_status_idx on public.pulse_reports (status, created_at desc);
create index if not exists pulse_reports_reporter_idx on public.pulse_reports (reporter_id, channel_id, created_at desc);
create index if not exists pulse_reports_stream_idx on public.pulse_reports (stream_id) where stream_id is not null;

create table if not exists public.pulse_raids (
  id              uuid primary key default gen_random_uuid(),
  from_channel_id uuid not null references public.pulse_accounts (id) on delete cascade,
  to_channel_id   uuid not null references public.pulse_accounts (id) on delete cascade,
  from_stream_id  uuid references public.pulse_streams (id) on delete set null,
  to_stream_id    uuid references public.pulse_streams (id) on delete set null,
  viewers         integer not null default 0,
  created_at      timestamptz not null default now(),
  constraint pulse_raids_self_check check (from_channel_id <> to_channel_id),
  constraint pulse_raids_viewers_check check (viewers >= 0)
);
create index if not exists pulse_raids_from_idx on public.pulse_raids (from_channel_id, created_at desc);
create index if not exists pulse_raids_to_idx on public.pulse_raids (to_channel_id, created_at desc);

-- updated_at bookkeeping
create or replace function public.pulse_touch_updated_at() returns trigger
language plpgsql security invoker set search_path = public as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

create or replace trigger pulse_accounts_touch before update on public.pulse_accounts
  for each row execute function public.pulse_touch_updated_at();
create or replace trigger pulse_subs_touch before update on public.pulse_subs
  for each row execute function public.pulse_touch_updated_at();
create or replace trigger pulse_rewards_touch before update on public.pulse_rewards
  for each row execute function public.pulse_touch_updated_at();
create or replace trigger pulse_redemptions_touch before update on public.pulse_redemptions
  for each row execute function public.pulse_touch_updated_at();
create or replace trigger pulse_reports_touch before update on public.pulse_reports
  for each row execute function public.pulse_touch_updated_at();
create or replace trigger pulse_settings_touch before update on public.pulse_settings
  for each row execute function public.pulse_touch_updated_at();

-- -------------------------------------------------------------------------------------------------
-- Seeds
-- -------------------------------------------------------------------------------------------------

create or replace function public.pulse_default_settings() returns jsonb
language sql immutable security invoker set search_path = public as $$
  select '{
    "revenueShare": 0.7,
    "subPrices": { "1": 500, "2": 1000, "3": 2500 },
    "subDays": 30,
    "minCheer": 10,
    "chatMaxLength": 300,
    "handleMin": 3,
    "handleMax": 20,
    "handleCooldownDays": 30,
    "pointsPerMinute": 10,
    "pointsSubMultiplier": 1.2,
    "pointsFollowBonus": 50,
    "categories": [
      { "id": "just-chatting", "label": "Just Chatting", "icon": "comments" },
      { "id": "street-racing", "label": "Street Racing", "icon": "flag-checkered" },
      { "id": "police",        "label": "Police & EMS",  "icon": "shield-halved" },
      { "id": "crime",         "label": "Crime",         "icon": "mask" },
      { "id": "business",      "label": "Business",      "icon": "briefcase" },
      { "id": "music",         "label": "Music",         "icon": "music" },
      { "id": "events",        "label": "Events",        "icon": "calendar-days" },
      { "id": "irl",           "label": "IRL",           "icon": "person-walking" },
      { "id": "gaming",        "label": "Arcade",        "icon": "gamepad" },
      { "id": "creative",      "label": "Creative",      "icon": "palette" },
      { "id": "talk-show",     "label": "Talk Shows",    "icon": "microphone-lines" },
      { "id": "news",          "label": "News",          "icon": "newspaper" }
    ],
    "imageHosts": ["i.imgur.com", "cdn.discordapp.com", "media.discordapp.net", "r2.fivemanage.com"],
    "bannedWords": [],
    "maxGiftCount": 20,
    "raidMinViewers": 0
  }'::jsonb
$$;

insert into public.pulse_settings (key, value)
values ('network', public.pulse_default_settings())
on conflict (key) do nothing;

do $$
begin
  if to_regclass('storage.buckets') is not null then
    insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
    values ('pulse-media', 'pulse-media', true, 2097152, array['image/jpeg', 'image/png', 'image/webp'])
    on conflict (id) do nothing;
  end if;
end;
$$;
