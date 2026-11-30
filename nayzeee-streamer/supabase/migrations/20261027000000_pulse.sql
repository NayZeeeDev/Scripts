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

-- -------------------------------------------------------------------------------------------------
-- Core helpers: time, envelopes, settings
-- -------------------------------------------------------------------------------------------------

-- ISO 8601 UTC with milliseconds, independent of the session time zone.
create or replace function public.pulse_iso(p_ts timestamptz) returns text
language sql immutable parallel safe security invoker set search_path = public as $$
  select to_char(p_ts at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"')
$$;

-- Success envelope. Empty / null fx entries are dropped so the gateway only sees real work.
create or replace function public.pulse_ok(p_data jsonb default '{}'::jsonb, p_fx jsonb default null) returns jsonb
language plpgsql stable security invoker set search_path = public as $$
declare
  v_fx jsonb;
begin
  if p_fx is not null and jsonb_typeof(p_fx) = 'object' then
    select coalesce(jsonb_object_agg(e.key, e.value), '{}'::jsonb) into v_fx
    from jsonb_each(p_fx) as e(key, value)
    where e.value <> 'null'::jsonb
      and not (jsonb_typeof(e.value) = 'array' and jsonb_array_length(e.value) = 0);
  end if;
  if v_fx is null or v_fx = '{}'::jsonb then
    return jsonb_build_object('ok', true, 'data', coalesce(p_data, '{}'::jsonb));
  end if;
  return jsonb_build_object('ok', true, 'data', coalesce(p_data, '{}'::jsonb), 'fx', v_fx);
end;
$$;

-- Error envelope with extra fields (wait, until, ...). Used where the caller needs the extras;
-- plain guard failures raise exception '<code>' instead.
create or replace function public.pulse_err(p_code text, p_message text default null, p_extra jsonb default '{}'::jsonb)
returns jsonb
language sql immutable security invoker set search_path = public as $$
  select coalesce(p_extra, '{}'::jsonb)
    || jsonb_build_object('ok', false, 'error', p_code, 'message', coalesce(p_message, replace(p_code, '_', ' ')))
$$;

create or replace function public.pulse_net_settings() returns jsonb
language sql stable security invoker set search_path = public as $$
  select public.pulse_default_settings()
    || coalesce((select s.value from public.pulse_settings s where s.key = 'network'), '{}'::jsonb)
$$;

create or replace function public.pulse_cfg_num(p_settings jsonb, p_key text, p_default numeric) returns numeric
language sql immutable security invoker set search_path = public as $$
  select case when jsonb_typeof(p_settings -> p_key) = 'number' then (p_settings ->> p_key)::numeric else p_default end
$$;

create or replace function public.pulse_cfg_words(p_settings jsonb, p_key text) returns text[]
language sql immutable security invoker set search_path = public as $$
  select coalesce(array_agg(distinct lower(btrim(w))) filter (where btrim(w) <> ''), '{}'::text[])
  from jsonb_array_elements_text(case when jsonb_typeof(p_settings -> p_key) = 'array' then p_settings -> p_key
                                      else '[]'::jsonb end) as t(w)
$$;

create or replace function public.pulse_sub_price(p_settings jsonb, p_tier integer) returns bigint
language sql immutable security invoker set search_path = public as $$
  select greatest(1, floor(case when jsonb_typeof(p_settings -> 'subPrices' -> (p_tier::text)) = 'number'
                                then (p_settings -> 'subPrices' ->> (p_tier::text))::numeric
                                else (array[500, 1000, 2500])[p_tier] end))::bigint
$$;

create or replace function public.pulse_revenue_share(p_settings jsonb) returns numeric
language sql immutable security invoker set search_path = public as $$
  select least(1, greatest(0, public.pulse_cfg_num(p_settings, 'revenueShare', 0.7)))
$$;

create or replace function public.pulse_category(p_settings jsonb, p_id text) returns jsonb
language sql immutable security invoker set search_path = public as $$
  select c from jsonb_array_elements(case when jsonb_typeof(p_settings -> 'categories') = 'array'
                                          then p_settings -> 'categories' else '[]'::jsonb end) as t(c)
  where c ->> 'id' = p_id
  limit 1
$$;

create or replace function public.pulse_default_chat_settings() returns jsonb
language sql immutable security invoker set search_path = public as $$
  select '{"slowMode":0,"followersOnly":-1,"subsOnly":false,"emoteOnly":false,"linksAllowed":false,"bannedWords":[]}'::jsonb
$$;

create or replace function public.pulse_default_sub_badges() returns jsonb
language sql immutable security invoker set search_path = public as $$
  select '{"1":{"name":"Tier 1","icon":"star","color":"#08afa2"},"2":{"name":"Tier 2","icon":"gem","color":"#e5a50a"},"3":{"name":"Tier 3","icon":"crown","color":"#e5484d"}}'::jsonb
$$;

-- 2n random hex characters (gen_random_uuid material, no pgcrypto).
create or replace function public.pulse_rand_hex(p_len integer) returns text
language sql volatile security invoker set search_path = public as $$
  select left(encode(sha256(convert_to(gen_random_uuid()::text || gen_random_uuid()::text || clock_timestamp()::text, 'UTF8')), 'hex'),
              least(greatest(p_len, 1), 64))
$$;

-- -------------------------------------------------------------------------------------------------
-- Parameter validation. Every failure raises '<code>' (default bad_request) with a readable detail.
-- -------------------------------------------------------------------------------------------------

create or replace function public.pulse_params(p_params jsonb) returns jsonb
language sql immutable security invoker set search_path = public as $$
  select case when jsonb_typeof(p_params) = 'object' then p_params else '{}'::jsonb end
$$;

create or replace function public.pulse_bad(p_detail text, p_code text default 'bad_request') returns void
language plpgsql security invoker set search_path = public as $$
begin
  raise exception using message = p_code, detail = p_detail;
end;
$$;

create or replace function public.pulse_clean_text(p_text text, p_multiline boolean default false) returns text
language sql immutable security invoker set search_path = public as $$
  select case when p_text is null then null
              when p_multiline then btrim(regexp_replace(regexp_replace(regexp_replace(replace(replace(p_text, E'\r\n', E'\n'), E'\r', E'\n'),
                     E'[\\x01-\\x08\\x0B\\x0C\\x0E-\\x1F\\x7F\\u200B\\u202A-\\u202E\\u2060-\\u2064\\u2066-\\u2069\\uFEFF]', '', 'g'),
                     E'\t', ' ', 'g'), E'\n{3,}', E'\n\n', 'g'), E' \n\t')
              else btrim(regexp_replace(regexp_replace(p_text, E'[\\u200B\\u202A-\\u202E\\u2060-\\u2064\\u2066-\\u2069\\uFEFF]', '', 'g'),
                     E'[\\x01-\\x1F\\x7F]+', ' ', 'g'))
         end
$$;

create or replace function public.pulse_p_text(
  p jsonb, p_key text, p_max integer, p_required boolean default true, p_min integer default 1,
  p_empty_code text default 'bad_request', p_long_code text default 'bad_request', p_multiline boolean default false)
returns text
language plpgsql security invoker set search_path = public as $$
declare
  v_val jsonb := p -> p_key;
  v_txt text;
begin
  if v_val is null or jsonb_typeof(v_val) = 'null' then
    if p_required then
      perform public.pulse_bad(format('params.%s is required', p_key), p_empty_code);
    end if;
    return null;
  end if;
  if jsonb_typeof(v_val) <> 'string' then
    perform public.pulse_bad(format('params.%s must be a string', p_key));
  end if;
  v_txt := public.pulse_clean_text(v_val #>> '{}', p_multiline);
  if v_txt = '' and not p_required and p_min > 0 then
    return null;
  end if;
  if char_length(v_txt) = 0 and p_min > 0 then
    perform public.pulse_bad(format('params.%s must not be empty', p_key), p_empty_code);
  end if;
  if char_length(v_txt) < p_min then
    perform public.pulse_bad(format('params.%s must be at least %s characters', p_key, p_min));
  end if;
  if char_length(v_txt) > p_max then
    perform public.pulse_bad(format('params.%s must be at most %s characters', p_key, p_max), p_long_code);
  end if;
  return v_txt;
end;
$$;

create or replace function public.pulse_p_num(
  p jsonb, p_key text, p_min numeric, p_max numeric, p_required boolean default true, p_default numeric default null)
returns numeric
language plpgsql security invoker set search_path = public as $$
declare
  v_val jsonb := p -> p_key;
  v_num numeric;
begin
  if v_val is null or jsonb_typeof(v_val) = 'null' then
    if p_required then
      perform public.pulse_bad(format('params.%s is required', p_key));
    end if;
    return p_default;
  end if;
  if jsonb_typeof(v_val) <> 'number' then
    perform public.pulse_bad(format('params.%s must be a number', p_key));
  end if;
  v_num := (v_val #>> '{}')::numeric;
  if v_num < p_min or v_num > p_max then
    perform public.pulse_bad(format('params.%s must be between %s and %s', p_key, p_min, p_max));
  end if;
  return v_num;
end;
$$;

create or replace function public.pulse_p_int(
  p jsonb, p_key text, p_min bigint, p_max bigint, p_required boolean default true, p_default bigint default null)
returns bigint
language plpgsql security invoker set search_path = public as $$
declare
  v_num numeric := public.pulse_p_num(p, p_key, p_min, p_max, p_required, p_default);
begin
  if v_num is not null and v_num <> trunc(v_num) then
    perform public.pulse_bad(format('params.%s must be an integer', p_key));
  end if;
  return v_num::bigint;
end;
$$;

create or replace function public.pulse_p_bool(p jsonb, p_key text, p_required boolean default false, p_default boolean default null)
returns boolean
language plpgsql security invoker set search_path = public as $$
declare
  v_val jsonb := p -> p_key;
begin
  if v_val is null or jsonb_typeof(v_val) = 'null' then
    if p_required then
      perform public.pulse_bad(format('params.%s is required', p_key));
    end if;
    return p_default;
  end if;
  if jsonb_typeof(v_val) <> 'boolean' then
    perform public.pulse_bad(format('params.%s must be true or false', p_key));
  end if;
  return (v_val #>> '{}')::boolean;
end;
$$;

create or replace function public.pulse_p_uuid(p jsonb, p_key text, p_required boolean default true) returns uuid
language plpgsql security invoker set search_path = public as $$
declare
  v_val jsonb := p -> p_key;
  v_txt text;
begin
  if v_val is null or jsonb_typeof(v_val) = 'null' then
    if p_required then
      perform public.pulse_bad(format('params.%s is required', p_key));
    end if;
    return null;
  end if;
  v_txt := btrim(coalesce(case when jsonb_typeof(v_val) = 'string' then v_val #>> '{}' end, ''));
  if v_txt !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    perform public.pulse_bad(format('params.%s must be a uuid', p_key));
  end if;
  return v_txt::uuid;
end;
$$;

-- Positive bigint id given as a number or a digit string (chat, activity and ledger ids).
create or replace function public.pulse_p_bigid(p jsonb, p_key text, p_required boolean default true) returns bigint
language plpgsql security invoker set search_path = public as $$
declare
  v_val jsonb := p -> p_key;
  v_txt text;
begin
  if v_val is null or jsonb_typeof(v_val) = 'null' then
    if p_required then
      perform public.pulse_bad(format('params.%s is required', p_key));
    end if;
    return null;
  end if;
  if jsonb_typeof(v_val) in ('string', 'number') then
    v_txt := btrim(v_val #>> '{}');
  end if;
  if v_txt is null or v_txt !~ '^[1-9][0-9]{0,17}$' then
    perform public.pulse_bad(format('params.%s must be a numeric id', p_key));
  end if;
  return v_txt::bigint;
end;
$$;

create or replace function public.pulse_p_enum(p jsonb, p_key text, p_allowed text[], p_required boolean default true,
  p_default text default null) returns text
language plpgsql security invoker set search_path = public as $$
declare
  v_val jsonb := p -> p_key;
begin
  if v_val is null or jsonb_typeof(v_val) = 'null' then
    if p_required then
      perform public.pulse_bad(format('params.%s is required', p_key));
    end if;
    return p_default;
  end if;
  if jsonb_typeof(v_val) <> 'string' or not ((v_val #>> '{}') = any (p_allowed)) then
    perform public.pulse_bad(format('params.%s must be one of %s', p_key, array_to_string(p_allowed, ', ')));
  end if;
  return v_val #>> '{}';
end;
$$;

create or replace function public.pulse_p_handle(p jsonb, p_key text, p_required boolean default true,
  p_code text default 'bad_request') returns text
language plpgsql security invoker set search_path = public as $$
declare
  v_val jsonb := p -> p_key;
  v_txt text;
begin
  if v_val is null or jsonb_typeof(v_val) = 'null' then
    if p_required then
      perform public.pulse_bad(format('params.%s is required', p_key), p_code);
    end if;
    return null;
  end if;
  v_txt := btrim(coalesce(case when jsonb_typeof(v_val) = 'string' then v_val #>> '{}' end, ''));
  if v_txt !~ '^[A-Za-z0-9_]{3,20}$' then
    perform public.pulse_bad(format('params.%s must be 3-20 characters of letters, numbers and underscores', p_key), p_code);
  end if;
  return v_txt;
end;
$$;

create or replace function public.pulse_check_color(p_val jsonb, p_path text) returns text
language plpgsql security invoker set search_path = public as $$
begin
  if jsonb_typeof(p_val) <> 'string' or btrim(p_val #>> '{}') !~ '^#[0-9a-fA-F]{6}$' then
    perform public.pulse_bad(format('%s must be a hex color like #08afa2', p_path));
  end if;
  return lower(btrim(p_val #>> '{}'));
end;
$$;

create or replace function public.pulse_check_icon(p_val jsonb, p_path text) returns text
language plpgsql security invoker set search_path = public as $$
declare
  v_txt text;
begin
  if jsonb_typeof(p_val) <> 'string' then
    perform public.pulse_bad(format('%s must be a Font Awesome icon name', p_path));
  end if;
  v_txt := lower(btrim(p_val #>> '{}'));
  if v_txt like 'fa-%' then
    v_txt := substr(v_txt, 4);
  end if;
  if v_txt !~ '^[a-z0-9][a-z0-9-]{0,39}$' then
    perform public.pulse_bad(format('%s must be a Font Awesome icon name like "bolt"', p_path));
  end if;
  return v_txt;
end;
$$;

-- Image URL (avatar, banner, panel image). Host allow-listing is the gateway's job; SQL only
-- refuses anything that is not a plain absolute http(s) URL.
create or replace function public.pulse_check_image(p_val jsonb, p_path text) returns text
language plpgsql security invoker set search_path = public as $$
declare
  v_txt text;
begin
  if p_val is null or jsonb_typeof(p_val) = 'null' then
    return null;
  end if;
  if jsonb_typeof(p_val) <> 'string' then
    perform public.pulse_bad(format('%s must be a URL string', p_path));
  end if;
  v_txt := btrim(p_val #>> '{}');
  if v_txt = '' then
    return null;
  end if;
  if char_length(v_txt) > 500 then
    perform public.pulse_bad(format('%s must be at most 500 characters', p_path), 'too_long');
  end if;
  if v_txt !~* '^https?://[a-z0-9.-]+(:[0-9]{1,5})?(/[^[:space:]]*)?$' then
    perform public.pulse_bad(format('%s must be an https image URL', p_path), 'bad_image_host');
  end if;
  return v_txt;
end;
$$;

create or replace function public.pulse_check_tags(p_val jsonb, p_path text, p_max integer default 6) returns text[]
language plpgsql security invoker set search_path = public as $$
declare
  v_out text[] := '{}';
  v_item jsonb;
  v_tag text;
begin
  if jsonb_typeof(p_val) <> 'array' then
    perform public.pulse_bad(format('%s must be an array', p_path));
  end if;
  if jsonb_array_length(p_val) > p_max then
    perform public.pulse_bad(format('%s must have at most %s items', p_path, p_max));
  end if;
  for v_item in select e from jsonb_array_elements(p_val) as t(e) loop
    if jsonb_typeof(v_item) <> 'string' then
      perform public.pulse_bad(format('%s items must be strings', p_path));
    end if;
    v_tag := lower(public.pulse_clean_text(v_item #>> '{}'));
    if v_tag !~ '^[a-z0-9- ]{1,20}$' then
      perform public.pulse_bad(format('%s items may only contain a-z, 0-9, - and spaces (max 20)', p_path));
    end if;
    if not (v_tag = any (v_out)) then
      v_out := v_out || v_tag;
    end if;
  end loop;
  return v_out;
end;
$$;

create or replace function public.pulse_check_language(p_val jsonb, p_path text) returns text
language plpgsql security invoker set search_path = public as $$
begin
  if jsonb_typeof(p_val) <> 'string' or lower(btrim(p_val #>> '{}')) !~ '^[a-z]{2,3}(-[a-z0-9]{2,8})?$' then
    perform public.pulse_bad(format('%s must be a language code like "en"', p_path));
  end if;
  return lower(btrim(p_val #>> '{}'));
end;
$$;

-- -------------------------------------------------------------------------------------------------
-- Actors, accounts, channels
-- -------------------------------------------------------------------------------------------------

create or replace function public.pulse_actor_ref(p_actor jsonb) returns text
language plpgsql immutable security invoker set search_path = public as $$
declare
  v_ref text;
begin
  if p_actor is null or jsonb_typeof(p_actor) <> 'object' or jsonb_typeof(p_actor -> 'ref') <> 'string' then
    raise exception using message = 'bad_request', detail = 'actor is required';
  end if;
  v_ref := btrim(p_actor ->> 'ref');
  if v_ref !~ '^[^[:space:][:cntrl:]]{3,128}$' then
    raise exception using message = 'bad_request', detail = 'actor.ref must be 3-128 characters without spaces';
  end if;
  return v_ref;
end;
$$;

create or replace function public.pulse_actor_name(p_actor jsonb) returns text
language sql immutable security invoker set search_path = public as $$
  select coalesce(nullif(left(public.pulse_clean_text(
           case when jsonb_typeof(p_actor -> 'name') = 'string' then p_actor ->> 'name' end), 64), ''), 'Player')
$$;

-- The actor's account on the calling server (all-null row when there is none).
create or replace function public.pulse_account_of(p_server uuid, p_actor jsonb) returns public.pulse_accounts
language sql stable security invoker set search_path = public as $$
  select a.* from public.pulse_accounts a where a.server_id = p_server and a.ref = public.pulse_actor_ref(p_actor)
$$;

create or replace function public.pulse_me(p_server uuid, p_actor jsonb, p_lock boolean default false)
returns public.pulse_accounts
language plpgsql security invoker set search_path = public as $$
declare
  v_ref text := public.pulse_actor_ref(p_actor);
  v_me public.pulse_accounts;
begin
  if p_lock then
    select a.* into v_me from public.pulse_accounts a where a.server_id = p_server and a.ref = v_ref for update;
  else
    select a.* into v_me from public.pulse_accounts a where a.server_id = p_server and a.ref = v_ref;
  end if;
  if v_me.id is null then
    raise exception using message = 'no_account', detail = 'Create your channel first';
  end if;
  return v_me;
end;
$$;

create or replace function public.pulse_channel(p_id uuid) returns public.pulse_accounts
language plpgsql stable security invoker set search_path = public as $$
declare
  v_ch public.pulse_accounts;
begin
  select a.* into v_ch from public.pulse_accounts a where a.id = p_id;
  if v_ch.id is null then
    raise exception using message = 'not_found', detail = 'Channel not found';
  end if;
  return v_ch;
end;
$$;

create or replace function public.pulse_account_by_handle(p_handle text) returns public.pulse_accounts
language sql stable security invoker set search_path = public as $$
  select a.* from public.pulse_accounts a where lower(a.handle) = lower(btrim(p_handle))
$$;

-- Row locks on up to two accounts in a fixed order (no deadlocks between concurrent transfers).
create or replace function public.pulse_lock_accounts(p_a uuid, p_b uuid default null) returns void
language sql security invoker set search_path = public as $$
  select null::void from (
    select a.id from public.pulse_accounts a where a.id in (p_a, p_b) order by a.id for update
  ) locked
$$;

create or replace function public.pulse_is_mod(p_channel uuid, p_account uuid) returns boolean
language sql stable security invoker set search_path = public as $$
  select p_account is not null
     and exists (select 1 from public.pulse_mods m where m.channel_id = p_channel and m.account_id = p_account)
$$;

create or replace function public.pulse_require_mod(p_channel uuid, p_me uuid) returns void
language plpgsql stable security invoker set search_path = public as $$
begin
  if p_channel is distinct from p_me and not public.pulse_is_mod(p_channel, p_me) then
    raise exception using message = 'forbidden', detail = 'Only the channel owner or a moderator can do that';
  end if;
end;
$$;

create or replace function public.pulse_active_ban(p_channel uuid, p_account uuid) returns public.pulse_bans
language sql stable security invoker set search_path = public as $$
  select b.* from public.pulse_bans b
  where b.channel_id = p_channel and b.account_id = p_account and (b.until is null or b.until > now())
$$;

create or replace function public.pulse_live_stream(p_channel uuid) returns public.pulse_streams
language sql stable security invoker set search_path = public as $$
  select s.* from public.pulse_streams s where s.channel_id = p_channel and s.status = 'live'
$$;

create or replace function public.pulse_active_sub(p_subscriber uuid, p_channel uuid) returns public.pulse_subs
language sql stable security invoker set search_path = public as $$
  select s.* from public.pulse_subs s
  where s.subscriber_id = p_subscriber and s.channel_id = p_channel and s.expires_at > now()
$$;

-- Sparks an account spent on a channel (cheers, subs, gifts, renewals), optionally since a time.
create or replace function public.pulse_sparks_given(p_account uuid, p_channel uuid, p_since timestamptz default null)
returns bigint
language sql stable security invoker set search_path = public as $$
  select coalesce(-sum(l.sparks), 0)::bigint from public.pulse_ledger l
  where l.counterparty_id = p_channel and l.account_id = p_account
    and l.kind in ('cheer', 'sub', 'gift', 'renew')
    and (p_since is null or l.created_at >= p_since)
$$;

-- Sparks every account spent on a channel, optionally since a time (goals, dashboards).
create or replace function public.pulse_sparks_received(p_channel uuid, p_since timestamptz default null) returns bigint
language sql stable security invoker set search_path = public as $$
  select coalesce(-sum(l.sparks), 0)::bigint from public.pulse_ledger l
  where l.counterparty_id = p_channel and l.kind in ('cheer', 'sub', 'gift', 'renew')
    and (p_since is null or l.created_at >= p_since)
$$;

create or replace function public.pulse_recount_subs(p_channel uuid) returns integer
language sql security invoker set search_path = public as $$
  update public.pulse_accounts a
     set subs_count = (select count(*) from public.pulse_subs s where s.channel_id = p_channel and s.expires_at > now())
   where a.id = p_channel
  returning a.subs_count
$$;

-- Earnings that may be cashed out under a mode: eligible earn credits (all servers, trusted
-- servers, or the account's own server) plus cashouts (negative) and refunds, clamped to
-- [0, earnings].
create or replace function public.pulse_cashoutable(p_account uuid, p_mode text default 'trusted') returns bigint
language sql stable security invoker set search_path = public as $$
  select greatest(0, least(a.earnings, coalesce((
    select sum(case
      when l.kind in ('cheer_earn', 'sub_earn', 'gift_earn', 'renew_earn') then
        case p_mode
          when 'all' then l.earnings
          when 'trusted' then case when srv.trusted then l.earnings else 0 end
          when 'own' then case when l.server_id = a.server_id then l.earnings else 0 end
          else 0
        end
      when l.kind in ('cashout', 'cashout_refund') then l.earnings
      else 0 end)
    from public.pulse_ledger l
    left join public.pulse_servers srv on srv.id = l.server_id
    where l.account_id = a.id and l.earnings <> 0), 0)))::bigint
  from public.pulse_accounts a
  where a.id = p_account
$$;

-- The only way balances change: one ledger row per change, the balance update in the same
-- statement. Refuses to go below zero (insufficient_sparks / insufficient_earnings).
create or replace function public.pulse_ledger_apply(
  p_account uuid, p_kind text, p_sparks bigint, p_earnings bigint, p_server uuid,
  p_counterparty uuid default null, p_ref text default null, p_note text default null, p_money numeric default null)
returns public.pulse_ledger
language plpgsql security invoker set search_path = public as $$
declare
  v_row public.pulse_ledger;
  v_sparks bigint := coalesce(p_sparks, 0);
  v_earn bigint := coalesce(p_earnings, 0);
  v_have public.pulse_accounts;
begin
  if v_sparks = 0 and v_earn = 0 then
    return null;
  end if;
  update public.pulse_accounts a
     set sparks = a.sparks + v_sparks,
         earnings = a.earnings + v_earn,
         lifetime_earnings = a.lifetime_earnings
           + case when p_kind in ('cheer_earn', 'sub_earn', 'gift_earn', 'renew_earn') then greatest(v_earn, 0) else 0 end
   where a.id = p_account and a.sparks + v_sparks >= 0 and a.earnings + v_earn >= 0;
  if not found then
    select a.* into v_have from public.pulse_accounts a where a.id = p_account;
    if v_have.id is null then
      raise exception using message = 'not_found', detail = 'Account not found';
    elsif v_have.sparks + v_sparks < 0 then
      raise exception using message = 'insufficient_sparks',
        detail = format('You need %s more Sparks', -(v_have.sparks + v_sparks));
    else
      raise exception using message = 'insufficient_earnings',
        detail = format('You only have %s earnings', v_have.earnings);
    end if;
  end if;
  insert into public.pulse_ledger (account_id, kind, sparks, earnings, money, server_id, counterparty_id, ref, note)
  values (p_account, p_kind, v_sparks, v_earn, p_money, p_server, p_counterparty, p_ref, left(p_note, 200))
  returning * into v_row;
  return v_row;
end;
$$;

-- -------------------------------------------------------------------------------------------------
-- DTO builders (ARCHITECTURE §2.1). Every action builds its output through these.
-- -------------------------------------------------------------------------------------------------

-- ServerRef = { id, slug, tag, name, color }
create or replace function public.pulse_dto_server(p_id uuid) returns jsonb
language sql stable security invoker set search_path = public as $$
  select jsonb_build_object('id', s.id, 'slug', s.slug, 'tag', s.tag, 'name', s.name, 'color', s.color)
  from public.pulse_servers s where s.id = p_id
$$;

-- { id, handle, name, avatar } (activity actors, redemptions)
create or replace function public.pulse_dto_mini(p_id uuid) returns jsonb
language sql stable security invoker set search_path = public as $$
  select jsonb_build_object('id', a.id, 'handle', a.handle, 'name', a.display_name, 'avatar', a.avatar_url)
  from public.pulse_accounts a where a.id = p_id
$$;

-- StreamCard
create or replace function public.pulse_dto_stream(s public.pulse_streams) returns jsonb
language sql stable security invoker set search_path = public as $$
  select jsonb_build_object(
    'id', s.id, 'channelId', s.channel_id, 'handle', a.handle, 'name', a.display_name, 'avatar', a.avatar_url,
    'accent', a.accent, 'verified', a.verified, 'partner', a.partner, 'title', s.title, 'category', s.category,
    'tags', to_jsonb(s.tags), 'language', s.language, 'mature', s.mature, 'viewers', s.viewers,
    'startedAt', public.pulse_iso(s.started_at), 'thumbnail', s.thumbnail_url, 'vertical', s.vertical,
    'scene', s.scene, 'server', public.pulse_dto_server(a.server_id))
  from public.pulse_accounts a where a.id = s.channel_id
$$;

create or replace function public.pulse_dto_stream_id(p_id uuid) returns jsonb
language sql stable security invoker set search_path = public as $$
  select public.pulse_dto_stream(s) from public.pulse_streams s where s.id = p_id
$$;

-- ChannelCard
create or replace function public.pulse_dto_card(a public.pulse_accounts) returns jsonb
language sql stable security invoker set search_path = public as $$
  select case when a.id is null then null else jsonb_build_object(
    'id', a.id, 'handle', a.handle, 'name', a.display_name, 'avatar', a.avatar_url, 'accent', a.accent,
    'verified', a.verified, 'partner', a.partner, 'followers', a.followers_count,
    'live', st.id is not null, 'stream', case when st.id is null then null else public.pulse_dto_stream(st) end,
    'server', public.pulse_dto_server(a.server_id), 'lastLiveAt', public.pulse_iso(a.last_live_at)) end
  from (select 1) as one
  left join public.pulse_streams st on st.channel_id = a.id and st.status = 'live'
$$;

create or replace function public.pulse_dto_card_id(p_id uuid) returns jsonb
language sql stable security invoker set search_path = public as $$
  select public.pulse_dto_card(a) from public.pulse_accounts a where a.id = p_id
$$;

-- Sub = { tier, months, streak, startedAt, expiresAt, autoRenew, gifted }
create or replace function public.pulse_dto_sub(s public.pulse_subs) returns jsonb
language sql stable security invoker set search_path = public as $$
  select case when s.id is null then null else jsonb_build_object(
    'tier', s.tier, 'months', s.months, 'streak', s.streak, 'startedAt', public.pulse_iso(s.started_at),
    'expiresAt', public.pulse_iso(s.expires_at), 'autoRenew', s.auto_renew, 'gifted', s.gifted_by is not null) end
$$;

-- Goal[] with live `current` values.
create or replace function public.pulse_dto_goals(a public.pulse_accounts) returns jsonb
language sql stable security invoker set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object(
      'id', g ->> 'id', 'type', g ->> 'type', 'title', coalesce(g ->> 'title', ''),
      'target', coalesce((g ->> 'target')::bigint, 1),
      'current', case g ->> 'type'
                   when 'followers' then a.followers_count::bigint
                   when 'subs' then a.subs_count::bigint
                   else public.pulse_sparks_received(a.id, (g ->> 'since')::timestamptz) end)
    order by e.ord), '[]'::jsonb)
  from jsonb_array_elements(coalesce(a.goals, '[]'::jsonb)) with ordinality as e(g, ord)
$$;

-- Channel without `viewer` (shared by Channel and Me).
create or replace function public.pulse_dto_channel_base(a public.pulse_accounts) returns jsonb
language sql stable security invoker set search_path = public as $$
  select public.pulse_dto_card(a) || jsonb_build_object(
    'bio', a.bio, 'banner', a.banner_url, 'socials', a.socials, 'panels', a.panels, 'schedule', a.schedule,
    'tags', to_jsonb(a.tags), 'language', a.language, 'mature', a.mature, 'pointsName', a.points_name,
    'pointsIcon', a.points_icon, 'subBadges', public.pulse_default_sub_badges() || a.sub_badges,
    'chatSettings', public.pulse_default_chat_settings() || a.chat_settings, 'goals', public.pulse_dto_goals(a),
    'stats', jsonb_build_object('followers', a.followers_count, 'subs', a.subs_count,
                                'totalStreams', a.total_streams, 'totalMinutes', a.total_minutes),
    'createdAt', public.pulse_iso(a.created_at))
$$;

-- Channel.viewer for a (possibly absent) viewing account.
create or replace function public.pulse_dto_viewer(p_channel uuid, p_viewer uuid) returns jsonb
language sql stable security invoker set search_path = public as $$
  select jsonb_build_object(
    'following', f.follower_id is not null,
    'notify', coalesce(f.notify, false),
    'isOwner', p_viewer is not null and p_viewer = p_channel,
    'isMod', public.pulse_is_mod(p_channel, p_viewer),
    'isBanned', b.account_id is not null,
    'bannedUntil', public.pulse_iso(b.until),
    'points', coalesce(pt.points, 0),
    'sub', case when sb.id is null then null else public.pulse_dto_sub(sb) end)
  from (select 1) as one
  left join public.pulse_follows f on f.follower_id = p_viewer and f.channel_id = p_channel
  left join public.pulse_bans b on b.channel_id = p_channel and b.account_id = p_viewer
                                and (b.until is null or b.until > now())
  left join public.pulse_points pt on pt.account_id = p_viewer and pt.channel_id = p_channel
  left join public.pulse_subs sb on sb.subscriber_id = p_viewer and sb.channel_id = p_channel and sb.expires_at > now()
$$;

-- Channel
create or replace function public.pulse_dto_channel(a public.pulse_accounts, p_viewer uuid) returns jsonb
language sql stable security invoker set search_path = public as $$
  select public.pulse_dto_channel_base(a) || jsonb_build_object('viewer', public.pulse_dto_viewer(a.id, p_viewer))
$$;

-- Me (cashoutable is shown for the default 'trusted' mode; wallet.get also lists every mode)
create or replace function public.pulse_dto_me(a public.pulse_accounts) returns jsonb
language sql stable security invoker set search_path = public as $$
  select case when a.id is null then null else public.pulse_dto_channel_base(a) || jsonb_build_object(
    'ref', a.ref, 'sparks', a.sparks, 'earnings', a.earnings, 'cashoutable', public.pulse_cashoutable(a.id, 'trusted'),
    'handleChangedAt', public.pulse_iso(a.handle_changed_at), 'notificationsOn', a.notifications_on) end
$$;

-- PastStream
create or replace function public.pulse_dto_past(s public.pulse_streams) returns jsonb
language sql stable security invoker set search_path = public as $$
  select case when s.id is null then null else jsonb_build_object(
    'id', s.id, 'title', s.title, 'category', s.category, 'startedAt', public.pulse_iso(s.started_at),
    'endedAt', public.pulse_iso(s.ended_at),
    'durationMin', floor(extract(epoch from coalesce(s.ended_at, now()) - s.started_at) / 60)::integer,
    'peakViewers', s.peak_viewers,
    'avgViewers', case when s.viewer_samples > 0 then round(s.viewer_sum::numeric / s.viewer_samples)::integer
                       else s.viewers end,
    'newFollowers', s.new_followers, 'newSubs', s.new_subs, 'sparks', s.sparks, 'chatMessages', s.chat_messages,
    'thumbnail', s.thumbnail_url) end
$$;

-- Chat badges of a sender in a channel, in contract order.
create or replace function public.pulse_badges(p_sender public.pulse_accounts, p_channel uuid) returns jsonb
language plpgsql stable security invoker set search_path = public as $$
declare
  v_out jsonb := '[]'::jsonb;
  v_sub public.pulse_subs;
  v_given bigint;
begin
  if p_sender.id is null then
    return v_out;
  end if;
  if p_sender.id = p_channel then
    v_out := v_out || to_jsonb('broadcaster'::text);
  end if;
  if public.pulse_is_mod(p_channel, p_sender.id) then
    v_out := v_out || to_jsonb('mod'::text);
  end if;
  if p_sender.verified then
    v_out := v_out || to_jsonb('verified'::text);
  end if;
  if p_sender.partner then
    v_out := v_out || to_jsonb('partner'::text);
  end if;
  v_sub := public.pulse_active_sub(p_sender.id, p_channel);
  if v_sub.id is not null then
    v_out := v_out || to_jsonb(format('sub:%s:%s', v_sub.tier, v_sub.months));
  end if;
  if p_sender.id <> p_channel then
    v_given := public.pulse_sparks_given(p_sender.id, p_channel);
    if v_given >= 100 then
      v_out := v_out || to_jsonb('sparks:' || case when v_given >= 100000 then 100000 when v_given >= 10000 then 10000
                                                   when v_given >= 5000 then 5000 when v_given >= 1000 then 1000
                                                   else 100 end);
    end if;
  end if;
  if v_sub.id is not null and v_sub.founder then
    v_out := v_out || to_jsonb('founder'::text);
  end if;
  return v_out;
end;
$$;

-- ChatMessage
create or replace function public.pulse_dto_chat(c public.pulse_chat) returns jsonb
language sql stable security invoker set search_path = public as $$
  select jsonb_build_object(
      'id', c.id::text, 'kind', c.kind, 'channelId', c.channel_id, 'streamId', c.stream_id, 'body', c.body,
      'sender', case when a.id is null then null else jsonb_build_object(
        'id', a.id, 'handle', a.handle, 'name', a.display_name, 'color', a.accent,
        'badges', public.pulse_badges(a, c.channel_id),
        'server', jsonb_build_object('tag', sv.tag, 'color', sv.color)) end,
      'at', public.pulse_iso(c.created_at))
    || case when c.amount is not null then jsonb_build_object('amount', c.amount) else '{}'::jsonb end
    || case when c.meta is not null then jsonb_build_object('meta', c.meta) else '{}'::jsonb end
  from (select 1) as one
  left join public.pulse_accounts a on a.id = c.sender_id
  left join public.pulse_servers sv on sv.id = a.server_id
$$;

-- Poll (myVote for p_viewer; winner once closed)
create or replace function public.pulse_dto_poll(p public.pulse_polls, p_viewer uuid default null) returns jsonb
language sql stable security invoker set search_path = public as $$
  with counts as (
    select v.option, count(*)::integer as n from public.pulse_poll_votes v where v.poll_id = p.id group by v.option
  ), opts as (
    select (o.ord - 1)::integer as idx, o.txt, coalesce(c.n, 0) as votes
    from jsonb_array_elements_text(p.options) with ordinality as o(txt, ord)
    left join counts c on c.option = o.ord - 1
  ), state as (
    select case when p.status = 'open' and p.ends_at > now() then 'open' else 'closed' end as status
  )
  select case when p.id is null then null else jsonb_build_object(
    'id', p.id, 'channelId', p.channel_id, 'question', p.question,
    'options', (select coalesce(jsonb_agg(jsonb_build_object('text', o.txt, 'votes', o.votes) order by o.idx), '[]'::jsonb) from opts o),
    'totalVotes', (select coalesce(sum(o.votes), 0)::integer from opts o),
    'endsAt', public.pulse_iso(p.ends_at),
    'status', st.status,
    'myVote', (select v.option::integer from public.pulse_poll_votes v where v.poll_id = p.id and v.account_id = p_viewer),
    'winner', case when st.status = 'closed'
                   then (select o.idx from opts o where o.votes > 0 order by o.votes desc, o.idx limit 1) end) end
  from state st
$$;

-- Reward
create or replace function public.pulse_dto_reward(r public.pulse_rewards) returns jsonb
language sql stable security invoker set search_path = public as $$
  select jsonb_build_object('id', r.id, 'title', r.title, 'cost', r.cost, 'prompt', r.prompt, 'color', r.color,
    'icon', r.icon, 'cooldown', r.cooldown, 'maxPerStream', r.max_per_stream, 'enabled', r.enabled, 'sort', r.sort)
$$;

-- Redemption
create or replace function public.pulse_dto_redemption(r public.pulse_redemptions) returns jsonb
language sql stable security invoker set search_path = public as $$
  select jsonb_build_object(
    'id', r.id,
    'reward', jsonb_build_object('id', r.reward_id, 'title', r.reward_title, 'cost', r.cost, 'color', r.reward_color,
                                 'icon', r.reward_icon),
    'account', public.pulse_dto_mini(r.account_id),
    'input', r.input, 'status', r.status, 'at', public.pulse_iso(r.created_at))
$$;

-- Activity
create or replace function public.pulse_dto_activity(x public.pulse_activity) returns jsonb
language sql stable security invoker set search_path = public as $$
  select jsonb_build_object('id', x.id::text, 'kind', x.kind, 'actor', public.pulse_dto_mini(x.actor_id), 'data', x.data,
                            'at', public.pulse_iso(x.created_at))
$$;

-- LedgerEntry
create or replace function public.pulse_dto_ledger(l public.pulse_ledger) returns jsonb
language sql stable security invoker set search_path = public as $$
  select jsonb_build_object('id', l.id::text, 'kind', l.kind, 'sparks', l.sparks, 'earnings', l.earnings,
                            'money', l.money, 'note', l.note, 'at', public.pulse_iso(l.created_at))
$$;

-- -------------------------------------------------------------------------------------------------
-- fx helpers (§2.3 realtime packets) and shared writers
-- -------------------------------------------------------------------------------------------------

-- Topic `event` → Event = { type, channelId, data, at }
create or replace function public.pulse_fx_event(p_room text, p_type text, p_channel uuid, p_data jsonb) returns jsonb
language sql stable security invoker set search_path = public as $$
  select jsonb_build_object('room', p_room, 'topic', 'event', 'payload', jsonb_build_object(
    'type', p_type, 'channelId', p_channel, 'data', coalesce(p_data, '{}'::jsonb), 'at', public.pulse_iso(now())))
$$;

-- Topic `chat` → one ChatMessage
create or replace function public.pulse_fx_chat(p_room text, p_message jsonb) returns jsonb
language sql immutable security invoker set search_path = public as $$
  select jsonb_build_object('room', p_room, 'topic', 'chat', 'payload', p_message)
$$;

-- [goal event] when the channel is live and has goals, else [].
create or replace function public.pulse_fx_goals(p_channel uuid) returns jsonb
language sql stable security invoker set search_path = public as $$
  select coalesce((
    select jsonb_build_array(public.pulse_fx_event(s.room, 'goal', a.id, jsonb_build_object('goals', public.pulse_dto_goals(a))))
    from public.pulse_accounts a
    join public.pulse_streams s on s.channel_id = a.id and s.status = 'live'
    where a.id = p_channel and jsonb_array_length(a.goals) > 0), '[]'::jsonb)
$$;

create or replace function public.pulse_chat_add(p_channel uuid, p_sender uuid, p_server uuid, p_kind text, p_body text,
  p_amount bigint default null, p_meta jsonb default null) returns public.pulse_chat
language plpgsql security invoker set search_path = public as $$
declare
  v_row public.pulse_chat;
  v_stream uuid;
begin
  select s.id into v_stream from public.pulse_streams s where s.channel_id = p_channel and s.status = 'live';
  insert into public.pulse_chat (channel_id, stream_id, sender_id, server_id, kind, body, amount, meta)
  values (p_channel, v_stream, p_sender, p_server, p_kind, left(coalesce(p_body, ''), 1000), p_amount, p_meta)
  returning * into v_row;
  return v_row;
end;
$$;

create or replace function public.pulse_activity_add(p_channel uuid, p_kind text, p_actor uuid, p_data jsonb)
returns public.pulse_activity
language sql security invoker set search_path = public as $$
  insert into public.pulse_activity (channel_id, kind, actor_id, data)
  values (p_channel, p_kind, p_actor, coalesce(p_data, '{}'::jsonb))
  returning *
$$;

-- A chat-kind announcement (follow, sparks, sub, gift, redeem, raid): pulse_chat row + activity row,
-- returns the broadcast list (chat message + event) for the channel's live room, if any.
create or replace function public.pulse_announce(p_channel uuid, p_sender uuid, p_server uuid, p_chat_kind text,
  p_body text, p_amount bigint, p_meta jsonb, p_activity_kind text, p_activity_data jsonb, p_event_type text,
  p_event_data jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_msg public.pulse_chat;
  v_room text;
  v_out jsonb := '[]'::jsonb;
begin
  v_msg := public.pulse_chat_add(p_channel, p_sender, p_server, p_chat_kind, p_body, p_amount, p_meta);
  if p_activity_kind is not null then
    perform public.pulse_activity_add(p_channel, p_activity_kind, p_sender, p_activity_data);
  end if;
  select s.room into v_room from public.pulse_streams s where s.id = v_msg.stream_id;
  if v_room is not null then
    v_out := v_out || jsonb_build_array(public.pulse_fx_chat(v_room, public.pulse_dto_chat(v_msg)));
    if p_event_type is not null then
      v_out := v_out || jsonb_build_array(public.pulse_fx_event(v_room, p_event_type, p_channel, p_event_data));
    end if;
  end if;
  return v_out;
end;
$$;

-- Ends a live stream (idempotent) and returns its row. Callers add the stream_end broadcast and
-- deleteRoom fx (pulse_fx_stream_end).
create or replace function public.pulse_stream_finish(p_stream uuid, p_reason text) returns public.pulse_streams
language plpgsql security invoker set search_path = public as $$
declare
  v_row public.pulse_streams;
begin
  update public.pulse_streams s
     set status = 'ended', ended_at = now(), end_reason = left(coalesce(nullif(btrim(p_reason), ''), 'ended'), 40),
         viewers = 0
   where s.id = p_stream and s.status = 'live'
  returning * into v_row;
  if v_row.id is not null then
    update public.pulse_accounts a
       set total_minutes = a.total_minutes + floor(extract(epoch from v_row.ended_at - v_row.started_at) / 60)::bigint,
           last_live_at = v_row.ended_at
     where a.id = v_row.channel_id;
    update public.pulse_polls p set status = 'closed', closed_at = now()
     where p.channel_id = v_row.channel_id and p.status = 'open';
    return v_row;
  end if;
  select s.* into v_row from public.pulse_streams s where s.id = p_stream;
  return v_row;
end;
$$;

create or replace function public.pulse_fx_stream_end(s public.pulse_streams) returns jsonb
language sql stable security invoker set search_path = public as $$
  select public.pulse_fx_event(s.room, 'stream_end', s.channel_id, jsonb_build_object('reason', s.end_reason))
$$;

-- Subscription renewals: renews due auto-renew subs when the subscriber can pay, otherwise ends
-- them, and keeps subs_count in step. Safe to call concurrently (one runner at a time).
create or replace function public.pulse_renew_subs() returns integer
language plpgsql security invoker set search_path = public as $$
declare
  v_set jsonb := public.pulse_net_settings();
  v_share numeric := public.pulse_revenue_share(v_set);
  v_days integer := greatest(1, floor(public.pulse_cfg_num(v_set, 'subDays', 30)))::integer;
  v_due record;
  v_sub public.pulse_subs;
  v_payer public.pulse_accounts;
  v_channel public.pulse_accounts;
  v_price bigint;
  v_count integer := 0;
  v_channels uuid[] := '{}';
  v_ch uuid;
begin
  if not pg_try_advisory_xact_lock(hashtext('pulse_renew_subs')) then
    return 0;
  end if;
  for v_due in
    select s.id, s.subscriber_id, s.channel_id from public.pulse_subs s
    where s.ended_at is null and s.expires_at <= now()
    order by s.expires_at
    limit 500
  loop
    perform public.pulse_lock_accounts(v_due.subscriber_id, v_due.channel_id);
    select s.* into v_sub from public.pulse_subs s
     where s.id = v_due.id and s.ended_at is null and s.expires_at <= now() for update;
    continue when v_sub.id is null;
    v_channels := v_channels || v_sub.channel_id;
    v_count := v_count + 1;
    select a.* into v_payer from public.pulse_accounts a where a.id = v_sub.subscriber_id;
    select a.* into v_channel from public.pulse_accounts a where a.id = v_sub.channel_id;
    v_price := public.pulse_sub_price(v_set, v_sub.tier);
    if v_sub.auto_renew and not v_payer.banned and not v_channel.banned and v_payer.sparks >= v_price then
      perform public.pulse_ledger_apply(v_payer.id, 'renew', -v_price, 0, v_payer.server_id, v_channel.id, v_sub.id::text,
                                        format('Tier %s renewal', v_sub.tier));
      perform public.pulse_ledger_apply(v_channel.id, 'renew_earn', 0, floor(v_price * v_share)::bigint, v_payer.server_id,
                                        v_payer.id, v_sub.id::text, format('Tier %s renewal', v_sub.tier));
      update public.pulse_subs s
         set months = s.months + 1,
             streak = case when s.expires_at < now() - interval '3 days' then 1 else s.streak + 1 end,
             expires_at = greatest(now(), s.expires_at) + make_interval(days => v_days)
       where s.id = v_sub.id
      returning * into v_sub;
      perform public.pulse_activity_add(v_channel.id, 'resub', v_payer.id, jsonb_build_object(
        'tier', v_sub.tier, 'months', v_sub.months, 'streak', v_sub.streak, 'renewed', true));
    else
      update public.pulse_subs s set ended_at = s.expires_at where s.id = v_sub.id;
    end if;
  end loop;
  foreach v_ch in array (select coalesce(array_agg(distinct c), '{}') from unnest(v_channels) as t(c)) loop
    perform public.pulse_recount_subs(v_ch);
  end loop;
  return v_count;
end;
$$;

-- Housekeeping shared by live.poll and the optional pg_cron job: ends streams without a heartbeat
-- for 60 s (reason 'stale'), closes polls past their end, renews / expires subscriptions.
create or replace function public.pulse_sweep() returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_id uuid;
  v_row public.pulse_streams;
  v_poll public.pulse_polls;
  v_ended jsonb := '[]'::jsonb;
  v_polls jsonb := '[]'::jsonb;
  v_subs integer;
begin
  for v_id in
    select s.id from public.pulse_streams s
    where s.status = 'live' and s.last_heartbeat < now() - interval '60 seconds'
    order by s.last_heartbeat
    for update skip locked
  loop
    v_row := public.pulse_stream_finish(v_id, 'stale');
    v_ended := v_ended || jsonb_build_array(jsonb_build_object('id', v_row.id, 'room', v_row.room,
                                                               'channelId', v_row.channel_id, 'reason', v_row.end_reason));
  end loop;
  for v_poll in
    update public.pulse_polls p set status = 'closed', closed_at = now()
     where p.status = 'open' and p.ends_at <= now()
    returning *
  loop
    v_polls := v_polls || jsonb_build_array(jsonb_build_object('id', v_poll.id, 'channelId', v_poll.channel_id));
  end loop;
  v_subs := public.pulse_renew_subs();
  return jsonb_build_object('ended', v_ended, 'polls', v_polls, 'subs', v_subs);
end;
$$;

-- -------------------------------------------------------------------------------------------------
-- Operator helpers
-- -------------------------------------------------------------------------------------------------

-- Creates a server or rotates its key. Returns the plaintext key ONCE ('pk_' + 48 hex); only
-- sha256(key) is stored.
create or replace function public.pulse_register_server(p_slug text, p_name text, p_tag text,
  p_color text default '#08afa2', p_network_admin boolean default false) returns text
language plpgsql security invoker set search_path = public as $$
declare
  v_slug text := lower(btrim(coalesce(p_slug, '')));
  v_name text := btrim(coalesce(p_name, ''));
  v_tag text := upper(btrim(coalesce(p_tag, '')));
  v_color text := lower(btrim(coalesce(p_color, '#08afa2')));
  v_key text;
begin
  if v_slug !~ '^[a-z0-9][a-z0-9_-]{0,39}$' then
    raise exception using message = 'bad_request', detail = 'slug must be 1-40 characters of a-z, 0-9, - and _';
  end if;
  if char_length(v_name) not between 1 and 64 then
    raise exception using message = 'bad_request', detail = 'name must be 1-64 characters';
  end if;
  if v_tag !~ '^[A-Z0-9]{2,6}$' then
    raise exception using message = 'bad_request', detail = 'tag must be 2-6 letters or digits';
  end if;
  if v_color !~ '^#[0-9a-f]{6}$' then
    raise exception using message = 'bad_request', detail = 'color must be a hex color like #08afa2';
  end if;
  v_key := 'pk_' || public.pulse_rand_hex(48);
  insert into public.pulse_servers (slug, name, tag, color, key_hash, network_admin)
  values (v_slug, v_name, v_tag, v_color, encode(sha256(convert_to(v_key, 'UTF8')), 'hex'), coalesce(p_network_admin, false))
  on conflict (slug) do update
    set name = excluded.name, tag = excluded.tag, color = excluded.color, key_hash = excluded.key_hash,
        network_admin = excluded.network_admin;
  return v_key;
end;
$$;

-- Gateway authentication: the server for a plaintext key (no row when unknown). Inactive servers
-- are returned too; the gateway refuses them.
create or replace function public.pulse_server_by_key(p_key text)
returns table (id uuid, slug text, name text, tag text, color text, trusted boolean, network_admin boolean, active boolean)
language plpgsql security invoker set search_path = public as $$
declare
  v_hash text;
begin
  if p_key is null or p_key !~ '^[A-Za-z0-9_-]{8,128}$' then
    return;
  end if;
  v_hash := encode(sha256(convert_to(p_key, 'UTF8')), 'hex');
  update public.pulse_servers s set last_seen = now()
   where s.key_hash = v_hash and (s.last_seen is null or s.last_seen < now() - interval '1 minute');
  return query
    select s.id, s.slug, s.name, s.tag, s.color, s.trusted, s.network_admin, s.active
    from public.pulse_servers s where s.key_hash = v_hash;
end;
$$;

create or replace function public.pulse_server_row(p_server uuid) returns public.pulse_servers
language plpgsql stable security invoker set search_path = public as $$
declare
  v_srv public.pulse_servers;
begin
  select s.* into v_srv from public.pulse_servers s where s.id = p_server;
  if v_srv.id is null or not v_srv.active then
    raise exception using message = 'unauthorized', detail = 'Unknown or disabled server';
  end if;
  return v_srv;
end;
$$;

-- Admin scope: a server manages its own accounts; a network admin server manages every account.
create or replace function public.pulse_admin_scope(p_server public.pulse_servers, p_target_server uuid) returns void
language plpgsql stable security invoker set search_path = public as $$
begin
  if not p_server.network_admin and p_target_server is distinct from p_server.id then
    raise exception using message = 'forbidden', detail = 'That account belongs to another server';
  end if;
end;
$$;

create or replace function public.pulse_p_time(p jsonb, p_key text, p_required boolean default false) returns timestamptz
language plpgsql security invoker set search_path = public as $$
declare
  v_txt text := public.pulse_p_text(p, p_key, 40, p_required);
begin
  if v_txt is null then
    return null;
  end if;
  if v_txt !~ '^\d{4}-\d{2}-\d{2}[T ]\d{2}:\d{2}(:\d{2}(\.\d{1,6})?)?(Z|[+-]\d{2}(:?\d{2})?)?$' then
    perform public.pulse_bad(format('params.%s must be an ISO 8601 timestamp', p_key));
  end if;
  begin
    return v_txt::timestamptz;
  exception when others then
    perform public.pulse_bad(format('params.%s must be an ISO 8601 timestamp', p_key));
  end;
  return null;
end;
$$;

-- -------------------------------------------------------------------------------------------------
-- Profile field validators (account.update)
-- -------------------------------------------------------------------------------------------------

create or replace function public.pulse_check_socials(p_val jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_out jsonb := '{}'::jsonb;
  v_key text;
  v_item jsonb;
  v_txt text;
begin
  if jsonb_typeof(p_val) = 'array' and jsonb_array_length(p_val) = 0 then
    return v_out;
  end if;
  if jsonb_typeof(p_val) <> 'object' then
    perform public.pulse_bad('params.socials must be an object');
  end if;
  for v_key, v_item in select e.key, e.value from jsonb_each(p_val) as e(key, value) loop
    if lower(btrim(v_key)) !~ '^[a-z0-9_]{1,20}$' then
      perform public.pulse_bad(format('params.socials key "%s" must be 1-20 characters of a-z, 0-9 and _', left(v_key, 40)));
    end if;
    continue when v_item is null or jsonb_typeof(v_item) = 'null';
    if jsonb_typeof(v_item) <> 'string' then
      perform public.pulse_bad(format('params.socials.%s must be a string', v_key));
    end if;
    v_txt := public.pulse_clean_text(v_item #>> '{}');
    continue when v_txt = '';
    if char_length(v_txt) > 80 then
      perform public.pulse_bad(format('params.socials.%s must be at most 80 characters', v_key), 'too_long');
    end if;
    v_out := v_out || jsonb_build_object(lower(btrim(v_key)), v_txt);
  end loop;
  if (select count(*) from jsonb_object_keys(v_out)) > 8 then
    perform public.pulse_bad('params.socials must have at most 8 entries');
  end if;
  return v_out;
end;
$$;

create or replace function public.pulse_check_panels(p_val jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_out jsonb := '[]'::jsonb;
  v_item jsonb;
  v_panel jsonb;
  v_id text;
  v_link text;
  v_idx integer := 0;
begin
  if jsonb_typeof(p_val) <> 'array' then
    perform public.pulse_bad('params.panels must be an array');
  end if;
  if jsonb_array_length(p_val) > 6 then
    perform public.pulse_bad('params.panels must have at most 6 items');
  end if;
  for v_item in select e from jsonb_array_elements(p_val) as t(e) loop
    if jsonb_typeof(v_item) <> 'object' then
      perform public.pulse_bad(format('params.panels[%s] must be an object', v_idx));
    end if;
    v_id := case when jsonb_typeof(v_item -> 'id') = 'string' then btrim(v_item ->> 'id') end;
    if v_id is null or v_id = '' then
      v_id := public.pulse_rand_hex(12);
    elsif v_id !~ '^[A-Za-z0-9_-]{1,40}$' then
      perform public.pulse_bad(format('params.panels[%s].id must be a short id', v_idx));
    end if;
    v_panel := jsonb_build_object(
      'id', v_id,
      'title', coalesce(public.pulse_p_text(v_item, 'title', 60, false, 0, 'bad_request', 'too_long'), ''),
      'body', coalesce(public.pulse_p_text(v_item, 'body', 600, false, 0, 'bad_request', 'too_long', true), ''));
    if v_item ? 'link' then
      v_link := public.pulse_p_text(v_item, 'link', 300, false, 0, 'bad_request', 'too_long');
      if v_link is not null and v_link <> '' and v_link !~* '^https://[a-z0-9.-]+(:[0-9]{1,5})?(/[^[:space:]]*)?$' then
        perform public.pulse_bad(format('params.panels[%s].link must be an https URL', v_idx));
      end if;
      v_panel := v_panel || jsonb_build_object('link', nullif(v_link, ''));
    end if;
    if v_item ? 'image' then
      v_panel := v_panel || jsonb_build_object('image',
        public.pulse_check_image(v_item -> 'image', format('params.panels[%s].image', v_idx)));
    end if;
    v_out := v_out || jsonb_build_array(v_panel);
    v_idx := v_idx + 1;
  end loop;
  return v_out;
end;
$$;

create or replace function public.pulse_check_schedule(p_val jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_out jsonb := '[]'::jsonb;
  v_item jsonb;
  v_idx integer := 0;
begin
  if jsonb_typeof(p_val) <> 'array' then
    perform public.pulse_bad('params.schedule must be an array');
  end if;
  if jsonb_array_length(p_val) > 21 then
    perform public.pulse_bad('params.schedule must have at most 21 items');
  end if;
  for v_item in select e from jsonb_array_elements(p_val) as t(e) loop
    if jsonb_typeof(v_item) <> 'object' then
      perform public.pulse_bad(format('params.schedule[%s] must be an object', v_idx));
    end if;
    if coalesce(v_item ->> 'start', '') !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'
       or coalesce(v_item ->> 'end', '') !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$' then
      perform public.pulse_bad(format('params.schedule[%s] start and end must be times "HH:MM"', v_idx));
    end if;
    v_out := v_out || jsonb_build_array(jsonb_build_object(
      'day', public.pulse_p_int(v_item, 'day', 0, 6),
      'start', v_item ->> 'start',
      'end', v_item ->> 'end',
      'title', coalesce(public.pulse_p_text(v_item, 'title', 60, false, 0, 'bad_request', 'too_long'), '')));
    v_idx := v_idx + 1;
  end loop;
  return v_out;
end;
$$;

-- Partial SubBadges merged over the current ones. A Lua array [b1, b2, b3] is keyed by tier.
create or replace function public.pulse_check_sub_badges(p_val jsonb, p_current jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_in jsonb := p_val;
  v_out jsonb := public.pulse_default_sub_badges() || coalesce(p_current, '{}'::jsonb);
  v_tier text;
  v_badge jsonb;
begin
  if jsonb_typeof(v_in) = 'array' then
    if jsonb_array_length(v_in) > 3 then
      perform public.pulse_bad('params.subBadges must have at most 3 tiers');
    end if;
    select coalesce(jsonb_object_agg(e.ord::text, e.b), '{}'::jsonb) into v_in
    from jsonb_array_elements(p_val) with ordinality as e(b, ord);
  end if;
  if jsonb_typeof(v_in) <> 'object' then
    perform public.pulse_bad('params.subBadges must be an object');
  end if;
  for v_tier, v_badge in select e.key, e.value from jsonb_each(v_in) as e(key, value) loop
    continue when v_badge is null or jsonb_typeof(v_badge) = 'null';
    if v_tier not in ('1', '2', '3') then
      perform public.pulse_bad('params.subBadges keys must be "1", "2" or "3"');
    end if;
    if jsonb_typeof(v_badge) <> 'object' then
      perform public.pulse_bad(format('params.subBadges.%s must be an object', v_tier));
    end if;
    v_out := v_out || jsonb_build_object(v_tier, jsonb_build_object(
      'name', public.pulse_p_text(v_badge, 'name', 24, true, 1, 'bad_request', 'too_long'),
      'icon', public.pulse_check_icon(v_badge -> 'icon', format('params.subBadges.%s.icon', v_tier)),
      'color', public.pulse_check_color(v_badge -> 'color', format('params.subBadges.%s.color', v_tier))));
  end loop;
  return v_out;
end;
$$;

-- Goals [{ id?, type, title, target }] → stored [{ id, type, title, target, since }]. Existing ids
-- keep their start time (Sparks goals count from it).
create or replace function public.pulse_check_goals(p_val jsonb, p_current jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_out jsonb := '[]'::jsonb;
  v_item jsonb;
  v_id uuid;
  v_since text;
  v_idx integer := 0;
begin
  if jsonb_typeof(p_val) <> 'array' then
    perform public.pulse_bad('params.goals must be an array');
  end if;
  if jsonb_array_length(p_val) > 5 then
    perform public.pulse_bad('params.goals must have at most 5 items');
  end if;
  for v_item in select e from jsonb_array_elements(p_val) as t(e) loop
    if jsonb_typeof(v_item) <> 'object' then
      perform public.pulse_bad(format('params.goals[%s] must be an object', v_idx));
    end if;
    v_id := public.pulse_p_uuid(v_item, 'id', false);
    v_since := null;
    if v_id is not null then
      select g ->> 'since' into v_since
      from jsonb_array_elements(coalesce(p_current, '[]'::jsonb)) as t(g) where g ->> 'id' = v_id::text limit 1;
    end if;
    v_out := v_out || jsonb_build_array(jsonb_build_object(
      'id', coalesce(v_id, gen_random_uuid()),
      'type', public.pulse_p_enum(v_item, 'type', array['followers', 'subs', 'sparks']),
      'title', coalesce(public.pulse_p_text(v_item, 'title', 60, false, 0, 'bad_request', 'too_long'), ''),
      'target', public.pulse_p_int(v_item, 'target', 1, 100000000),
      'since', coalesce(v_since, public.pulse_iso(now()))));
    v_idx := v_idx + 1;
  end loop;
  return v_out;
end;
$$;

-- Creates the actor's account with a unique handle derived from the display name.
create or replace function public.pulse_account_create(p_server uuid, p_ref text, p_name text) returns public.pulse_accounts
language plpgsql security invoker set search_path = public as $$
declare
  v_set jsonb := public.pulse_net_settings();
  v_min integer := least(20, greatest(3, floor(public.pulse_cfg_num(v_set, 'handleMin', 3))))::integer;
  v_max integer := greatest(v_min, least(20, floor(public.pulse_cfg_num(v_set, 'handleMax', 20))))::integer;
  v_name text := coalesce(nullif(left(public.pulse_clean_text(p_name), 40), ''), 'Player');
  v_base text;
  v_try text;
  v_n integer := 1;
  v_row public.pulse_accounts;
begin
  v_base := regexp_replace(v_name, '[^A-Za-z0-9_]+', '', 'g');
  if char_length(v_base) < v_min then
    v_base := v_base || 'Live';
  end if;
  if char_length(v_base) < v_min then
    v_base := rpad(v_base, v_min, '0');
  end if;
  v_base := left(v_base, v_max);
  loop
    v_try := case when v_n = 1 then v_base
                  when v_n <= 200 then left(v_base, v_max - char_length(v_n::text)) || v_n::text
                  else left(v_base, greatest(0, v_max - 6)) || public.pulse_rand_hex(6) end;
    if char_length(v_try) < 3 then
      v_try := rpad(v_try, 3, '0');
    end if;
    if not exists (select 1 from public.pulse_accounts a where lower(a.handle) = lower(v_try)) then
      insert into public.pulse_accounts (server_id, ref, handle, display_name)
      values (p_server, p_ref, v_try, v_name)
      on conflict do nothing
      returning * into v_row;
      if v_row.id is not null then
        return v_row;
      end if;
      select a.* into v_row from public.pulse_accounts a where a.server_id = p_server and a.ref = p_ref;
      if v_row.id is not null then
        return v_row;
      end if;
    end if;
    v_n := v_n + 1;
    if v_n > 260 then
      raise exception using message = 'internal', detail = 'Could not derive a unique handle';
    end if;
  end loop;
end;
$$;

-- -------------------------------------------------------------------------------------------------
-- Actions: server and discovery
-- -------------------------------------------------------------------------------------------------

-- server.hello [S] {} → { server: ServerRef & { trusted, networkAdmin }, settings }
create or replace function public.pulse_act_server_hello(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_srv public.pulse_servers := public.pulse_server_row(p_server);
begin
  return public.pulse_ok(jsonb_build_object(
    'server', public.pulse_dto_server(v_srv.id) || jsonb_build_object('trusted', v_srv.trusted, 'networkAdmin', v_srv.network_admin),
    'settings', public.pulse_net_settings()));
end;
$$;

-- live.poll [S] { since? } → { cursor, live, wentLive: [{ stream, refs }] }
create or replace function public.pulse_act_live_poll(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_srv public.pulse_servers := public.pulse_server_row(p_server);
  v_p jsonb := public.pulse_params(p_params);
  v_since timestamptz := public.pulse_p_time(v_p, 'since');
  v_sweep jsonb;
  v_item jsonb;
  v_broadcast jsonb := '[]'::jsonb;
  v_rooms jsonb := '[]'::jsonb;
  v_live jsonb;
  v_went jsonb := '[]'::jsonb;
  v_poll public.pulse_polls;
  v_room text;
begin
  v_sweep := public.pulse_sweep();
  for v_item in select e from jsonb_array_elements(v_sweep -> 'ended') as t(e) loop
    v_broadcast := v_broadcast || jsonb_build_array(public.pulse_fx_event(v_item ->> 'room', 'stream_end',
      (v_item ->> 'channelId')::uuid, jsonb_build_object('reason', v_item ->> 'reason')));
    v_rooms := v_rooms || jsonb_build_array(v_item ->> 'room');
  end loop;
  for v_item in select e from jsonb_array_elements(v_sweep -> 'polls') as t(e) loop
    select p.* into v_poll from public.pulse_polls p where p.id = (v_item ->> 'id')::uuid;
    select s.room into v_room from public.pulse_streams s where s.channel_id = v_poll.channel_id and s.status = 'live';
    if v_room is not null then
      v_broadcast := v_broadcast || jsonb_build_array(public.pulse_fx_event(v_room, 'poll_end', v_poll.channel_id,
        public.pulse_dto_poll(v_poll, null)));
    end if;
  end loop;

  select coalesce(jsonb_agg(public.pulse_dto_stream(s) order by s.viewers desc, s.started_at desc), '[]'::jsonb)
    into v_live
  from public.pulse_streams s where s.status = 'live';

  if v_since is not null then
    select coalesce(jsonb_agg(jsonb_build_object(
             'stream', public.pulse_dto_stream(s),
             'refs', coalesce((
               select jsonb_agg(f_acc.ref order by f_acc.ref)
               from public.pulse_follows f
               join public.pulse_accounts f_acc on f_acc.id = f.follower_id
               where f.channel_id = s.channel_id and f.notify and f_acc.server_id = v_srv.id
                 and f_acc.notifications_on and not f_acc.banned), '[]'::jsonb))
           order by s.started_at), '[]'::jsonb)
      into v_went
    from public.pulse_streams s
    where s.status = 'live' and s.started_at > v_since;
  end if;

  return public.pulse_ok(
    jsonb_build_object('cursor', public.pulse_iso(now()), 'live', v_live, 'wentLive', v_went),
    jsonb_build_object('broadcast', v_broadcast, 'deleteRoom', case when jsonb_array_length(v_rooms) > 0 then v_rooms end));
end;
$$;

-- -------------------------------------------------------------------------------------------------
-- Actions: accounts and profile
-- -------------------------------------------------------------------------------------------------

-- account.me [A] { create?, name? } → { account: Me|null }
create or replace function public.pulse_act_account_me(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_srv public.pulse_servers := public.pulse_server_row(p_server);
  v_p jsonb := public.pulse_params(p_params);
  v_create boolean := public.pulse_p_bool(v_p, 'create', false, false);
  v_name text := public.pulse_p_text(v_p, 'name', 64, false);
  v_me public.pulse_accounts := public.pulse_account_of(p_server, p_actor);
begin
  if v_me.id is null and v_create then
    v_me := public.pulse_account_create(v_srv.id, public.pulse_actor_ref(p_actor), coalesce(v_name, public.pulse_actor_name(p_actor)));
  end if;
  return public.pulse_ok(jsonb_build_object('account', public.pulse_dto_me(v_me)));
end;
$$;

-- account.update [A] partial profile → { account: Me }
create or replace function public.pulse_act_account_update(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_p jsonb := public.pulse_params(p_params);
  v_set jsonb := public.pulse_net_settings();
  v_me public.pulse_accounts;
  v_handle text;
  v_min integer;
  v_max integer;
  v_days integer;
  v_handle_changed boolean := false;
  v_goals jsonb;
  v_fx jsonb := '[]'::jsonb;
begin
  perform public.pulse_server_row(p_server);
  v_me := public.pulse_me(p_server, p_actor, true);
  if not (v_p ?| array['handle', 'name', 'bio', 'avatar', 'banner', 'accent', 'socials', 'panels', 'schedule', 'tags',
                       'language', 'mature', 'pointsName', 'pointsIcon', 'subBadges', 'goals', 'notificationsOn']) then
    perform public.pulse_bad('params must include at least one profile field');
  end if;

  if v_p ? 'handle' and v_p -> 'handle' <> 'null' then
    v_handle := public.pulse_p_handle(v_p, 'handle', true, 'handle_invalid');
    v_min := greatest(3, floor(public.pulse_cfg_num(v_set, 'handleMin', 3)))::integer;
    v_max := least(20, floor(public.pulse_cfg_num(v_set, 'handleMax', 20)))::integer;
    if char_length(v_handle) < v_min or char_length(v_handle) > v_max then
      raise exception using message = 'handle_invalid', detail = format('Handles are %s-%s characters', v_min, v_max);
    end if;
    if lower(v_handle) <> lower(v_me.handle) then
      if exists (select 1 from public.pulse_accounts a where lower(a.handle) = lower(v_handle) and a.id <> v_me.id) then
        raise exception using message = 'handle_taken', detail = 'That handle is taken';
      end if;
      v_days := greatest(0, floor(public.pulse_cfg_num(v_set, 'handleCooldownDays', 30)))::integer;
      if v_me.handle_changed_at is not null and v_me.handle_changed_at + make_interval(days => v_days) > now() then
        raise exception using message = 'handle_cooldown', detail = format('You can change your handle again on %s',
          to_char((v_me.handle_changed_at + make_interval(days => v_days)) at time zone 'UTC', 'YYYY-MM-DD'));
      end if;
      v_handle_changed := true;
    elsif v_handle = v_me.handle then
      v_handle := null;
    end if;
  end if;

  if v_p ? 'goals' and jsonb_typeof(v_p -> 'goals') <> 'null' then
    v_goals := public.pulse_check_goals(v_p -> 'goals', v_me.goals);
  end if;

  update public.pulse_accounts a set
    handle = coalesce(v_handle, a.handle),
    handle_changed_at = case when v_handle_changed then now() else a.handle_changed_at end,
    display_name = coalesce(public.pulse_p_text(v_p, 'name', 40, false, 1, 'bad_request', 'too_long'), a.display_name),
    bio = case when v_p ? 'bio'
               then coalesce(public.pulse_p_text(v_p, 'bio', 400, false, 0, 'bad_request', 'too_long', true), '')
               else a.bio end,
    avatar_url = case when v_p ? 'avatar' then public.pulse_check_image(v_p -> 'avatar', 'params.avatar') else a.avatar_url end,
    banner_url = case when v_p ? 'banner' then public.pulse_check_image(v_p -> 'banner', 'params.banner') else a.banner_url end,
    accent = case when v_p ? 'accent' and v_p -> 'accent' <> 'null'
                  then public.pulse_check_color(v_p -> 'accent', 'params.accent') else a.accent end,
    socials = case when v_p ? 'socials' and v_p -> 'socials' <> 'null' then public.pulse_check_socials(v_p -> 'socials')
                   else a.socials end,
    panels = case when v_p ? 'panels' and v_p -> 'panels' <> 'null' then public.pulse_check_panels(v_p -> 'panels')
                  else a.panels end,
    schedule = case when v_p ? 'schedule' and v_p -> 'schedule' <> 'null' then public.pulse_check_schedule(v_p -> 'schedule')
                    else a.schedule end,
    tags = case when v_p ? 'tags' and v_p -> 'tags' <> 'null' then public.pulse_check_tags(v_p -> 'tags', 'params.tags', 6)
                else a.tags end,
    language = case when v_p ? 'language' and v_p -> 'language' <> 'null'
                    then public.pulse_check_language(v_p -> 'language', 'params.language') else a.language end,
    mature = coalesce(public.pulse_p_bool(v_p, 'mature'), a.mature),
    points_name = coalesce(public.pulse_p_text(v_p, 'pointsName', 24, false, 1, 'bad_request', 'too_long'), a.points_name),
    points_icon = case when v_p ? 'pointsIcon' and v_p -> 'pointsIcon' <> 'null'
                       then public.pulse_check_icon(v_p -> 'pointsIcon', 'params.pointsIcon') else a.points_icon end,
    sub_badges = case when v_p ? 'subBadges' and v_p -> 'subBadges' <> 'null'
                      then public.pulse_check_sub_badges(v_p -> 'subBadges', a.sub_badges) else a.sub_badges end,
    goals = coalesce(v_goals, a.goals),
    notifications_on = coalesce(public.pulse_p_bool(v_p, 'notificationsOn'), a.notifications_on)
  where a.id = v_me.id
  returning * into v_me;

  if v_goals is not null then
    v_fx := public.pulse_fx_goals(v_me.id);
  end if;
  return public.pulse_ok(jsonb_build_object('account', public.pulse_dto_me(v_me)), jsonb_build_object('broadcast', v_fx));
end;
$$;

-- account.handle_check [A] { handle } → { available, reason?: "taken"|"invalid"|"cooldown" }
create or replace function public.pulse_act_account_handle_check(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_p jsonb := public.pulse_params(p_params);
  v_set jsonb := public.pulse_net_settings();
  v_handle text;
  v_me public.pulse_accounts;
  v_min integer := greatest(3, floor(public.pulse_cfg_num(v_set, 'handleMin', 3)))::integer;
  v_max integer := least(20, floor(public.pulse_cfg_num(v_set, 'handleMax', 20)))::integer;
  v_days integer := greatest(0, floor(public.pulse_cfg_num(v_set, 'handleCooldownDays', 30)))::integer;
begin
  perform public.pulse_server_row(p_server);
  v_handle := public.pulse_p_text(v_p, 'handle', 64);
  v_me := public.pulse_account_of(p_server, p_actor);
  if v_handle !~ '^[A-Za-z0-9_]+$' or char_length(v_handle) < v_min or char_length(v_handle) > v_max then
    return public.pulse_ok(jsonb_build_object('available', false, 'reason', 'invalid'));
  end if;
  if v_me.id is not null and lower(v_handle) = lower(v_me.handle) then
    return public.pulse_ok(jsonb_build_object('available', true));
  end if;
  if exists (select 1 from public.pulse_accounts a where lower(a.handle) = lower(v_handle)) then
    return public.pulse_ok(jsonb_build_object('available', false, 'reason', 'taken'));
  end if;
  if v_me.id is not null and v_me.handle_changed_at is not null
     and v_me.handle_changed_at + make_interval(days => v_days) > now() then
    return public.pulse_ok(jsonb_build_object('available', false, 'reason', 'cooldown',
      'until', public.pulse_iso(v_me.handle_changed_at + make_interval(days => v_days))));
  end if;
  return public.pulse_ok(jsonb_build_object('available', true));
end;
$$;

-- media.upload [A] { kind, contentType, streamId?, _publicBase } → { uploadUrl, method, headers, publicUrl } (via fx.upload)
create or replace function public.pulse_act_media_upload(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_p jsonb := public.pulse_params(p_params);
  v_me public.pulse_accounts;
  v_kind text := public.pulse_p_enum(v_p, 'kind', array['avatar', 'banner', 'thumbnail', 'panel']);
  v_type text := public.pulse_p_enum(v_p, 'contentType', array['image/jpeg', 'image/png', 'image/webp']);
  v_stream_id uuid := public.pulse_p_uuid(v_p, 'streamId', v_kind = 'thumbnail');
  v_base text := rtrim(public.pulse_p_text(v_p, '_publicBase', 500, false), '/');
  v_stream public.pulse_streams;
  v_path text;
  v_public text;
  v_upsert boolean := false;
begin
  perform public.pulse_server_row(p_server);
  v_me := public.pulse_me(p_server, p_actor);
  if v_base is not null and v_base !~* '^https?://' then
    perform public.pulse_bad('params._publicBase must be an http(s) URL');
  end if;
  if v_kind = 'thumbnail' then
    select s.* into v_stream from public.pulse_streams s where s.id = v_stream_id for update;
    if v_stream.id is null then
      raise exception using message = 'not_found', detail = 'Stream not found';
    end if;
    if v_stream.channel_id <> v_me.id then
      raise exception using message = 'forbidden', detail = 'That is not your stream';
    end if;
    if v_base is null then
      perform public.pulse_bad('params._publicBase is required for thumbnails');
    end if;
    v_path := 'thumbs/' || v_stream.id::text || '.jpg';
    v_public := v_base || '/' || v_path || '?v=' || floor(extract(epoch from now()))::bigint::text;
    v_upsert := true;
    update public.pulse_streams s set thumbnail_url = v_public where s.id = v_stream.id;
  else
    v_path := case v_kind when 'avatar' then 'avatars' when 'banner' then 'banners' else 'panels' end
              || '/' || v_me.id::text || '/' || public.pulse_rand_hex(16) || '.jpg';
    v_public := case when v_base is not null then v_base || '/' || v_path end;
  end if;
  return public.pulse_ok(
    jsonb_build_object('path', v_path, 'publicUrl', v_public),
    jsonb_build_object('upload', jsonb_build_object('bucket', 'pulse-media', 'path', v_path, 'contentType', v_type,
                                                    'upsert', v_upsert)));
end;
$$;

-- -------------------------------------------------------------------------------------------------
-- Actions: browse
-- -------------------------------------------------------------------------------------------------

-- Categories from settings with live totals: [{ id, label, icon, viewers, streams }], optionally
-- filtered by a search term (id or label).
create or replace function public.pulse_category_stats(p_settings jsonb, p_like text default null) returns jsonb
language sql stable security invoker set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object(
      'id', c ->> 'id', 'label', coalesce(c ->> 'label', c ->> 'id'), 'icon', coalesce(c ->> 'icon', 'tv'),
      'viewers', coalesce(x.viewers, 0), 'streams', coalesce(x.streams, 0))
    order by coalesce(x.viewers, 0) desc, coalesce(x.streams, 0) desc, e.ord), '[]'::jsonb)
  from jsonb_array_elements(case when jsonb_typeof(p_settings -> 'categories') = 'array'
                                 then p_settings -> 'categories' else '[]'::jsonb end) with ordinality as e(c, ord)
  left join (
    select s.category, sum(s.viewers)::bigint as viewers, count(*)::integer as streams
    from public.pulse_streams s where s.status = 'live' group by s.category
  ) x on x.category = c ->> 'id'
  where p_like is null or (c ->> 'id') ilike p_like or (c ->> 'label') ilike p_like
$$;

create or replace function public.pulse_like_pattern(p_q text) returns text
language sql immutable security invoker set search_path = public as $$
  select '%' || replace(replace(replace(p_q, '\', '\\'), '%', '\%'), '_', '\_') || '%'
$$;

-- browse.home [A] {} → { live (40), following, categories, recommended (12), servers }
create or replace function public.pulse_act_browse_home(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_me public.pulse_accounts;
  v_set jsonb := public.pulse_net_settings();
  v_live jsonb;
  v_following jsonb;
  v_recommended jsonb;
  v_servers jsonb;
begin
  perform public.pulse_server_row(p_server);
  v_me := public.pulse_account_of(p_server, p_actor);

  select coalesce(jsonb_agg(public.pulse_dto_stream(s) order by s.viewers desc, s.started_at desc), '[]'::jsonb) into v_live
  from (select st.* from public.pulse_streams st where st.status = 'live'
        order by st.viewers desc, st.started_at desc limit 40) s;

  select coalesce(jsonb_agg(public.pulse_dto_stream(s) order by s.viewers desc, s.started_at desc), '[]'::jsonb)
    into v_following
  from public.pulse_streams s
  join public.pulse_follows f on f.channel_id = s.channel_id and f.follower_id = v_me.id
  where s.status = 'live';

  select coalesce(jsonb_agg(public.pulse_dto_card(a) order by a.live desc, a.followers_count desc, a.created_at desc), '[]'::jsonb)
    into v_recommended
  from (
    select acc.*, exists (select 1 from public.pulse_streams st where st.channel_id = acc.id and st.status = 'live') as live
    from public.pulse_accounts acc
    where not acc.banned and acc.id is distinct from v_me.id
      and not exists (select 1 from public.pulse_follows f where f.follower_id = v_me.id and f.channel_id = acc.id)
    order by live desc, acc.followers_count desc, acc.created_at desc
    limit 12
  ) a;

  select coalesce(jsonb_agg(public.pulse_dto_server(srv.id) || jsonb_build_object('live', srv.live)
                            order by srv.live desc, srv.name), '[]'::jsonb)
    into v_servers
  from (
    select s.id, s.name,
           (select count(*) from public.pulse_streams st where st.server_id = s.id and st.status = 'live')::integer as live
    from public.pulse_servers s where s.active
  ) srv;

  return public.pulse_ok(jsonb_build_object('live', v_live, 'following', v_following,
    'categories', public.pulse_category_stats(v_set), 'recommended', v_recommended, 'servers', v_servers));
end;
$$;

-- browse.live [A] { category?, server?, sort?, limit?, offset? } → { streams, total }
create or replace function public.pulse_act_browse_live(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_p jsonb := public.pulse_params(p_params);
  v_category text := lower(public.pulse_p_text(v_p, 'category', 40, false));
  v_slug text := lower(public.pulse_p_text(v_p, 'server', 40, false));
  v_sort text := public.pulse_p_enum(v_p, 'sort', array['viewers', 'recent'], false, 'viewers');
  v_limit integer := public.pulse_p_int(v_p, 'limit', 1, 100, false, 60);
  v_offset integer := public.pulse_p_int(v_p, 'offset', 0, 1000000, false, 0);
  v_total integer;
  v_streams jsonb;
begin
  perform public.pulse_server_row(p_server);
  perform public.pulse_actor_ref(p_actor);
  if v_category is not null and v_category !~ '^[a-z0-9][a-z0-9_-]{0,39}$' then
    perform public.pulse_bad('params.category must be a slug');
  end if;
  if v_slug is not null and v_slug !~ '^[a-z0-9][a-z0-9_-]{0,39}$' then
    perform public.pulse_bad('params.server must be a slug');
  end if;
  with filtered as (
    select s.* from public.pulse_streams s
    join public.pulse_servers srv on srv.id = s.server_id
    where s.status = 'live'
      and (v_category is null or s.category = v_category)
      and (v_slug is null or srv.slug = v_slug)
  )
  select (select count(*) from filtered)::integer,
         coalesce((select jsonb_agg(public.pulse_dto_stream(page) order by page.rn)
                   from (select f.*, row_number() over (
                           order by case when v_sort = 'recent' then extract(epoch from f.started_at) else f.viewers end desc,
                                    f.started_at desc, f.id) as rn
                         from filtered f
                         order by rn
                         limit v_limit offset v_offset) page), '[]'::jsonb)
    into v_total, v_streams;
  return public.pulse_ok(jsonb_build_object('streams', v_streams, 'total', v_total));
end;
$$;

-- browse.search [A] { q } → { channels, streams, categories }
create or replace function public.pulse_act_browse_search(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_p jsonb := public.pulse_params(p_params);
  v_q text := public.pulse_p_text(v_p, 'q', 64);
  v_like text := public.pulse_like_pattern(v_q);
  v_channels jsonb;
  v_streams jsonb;
begin
  perform public.pulse_server_row(p_server);
  perform public.pulse_actor_ref(p_actor);
  select coalesce(jsonb_agg(public.pulse_dto_card(a) order by a.exact desc, a.live desc, a.followers_count desc, a.handle), '[]'::jsonb)
    into v_channels
  from (
    select acc.*, lower(acc.handle) = lower(v_q) as exact,
           exists (select 1 from public.pulse_streams st where st.channel_id = acc.id and st.status = 'live') as live
    from public.pulse_accounts acc
    where not acc.banned and (acc.handle ilike v_like or acc.display_name ilike v_like)
    order by lower(acc.handle) = lower(v_q) desc, acc.followers_count desc
    limit 20
  ) a;

  select coalesce(jsonb_agg(public.pulse_dto_stream(s) order by s.viewers desc, s.started_at desc), '[]'::jsonb) into v_streams
  from (
    select st.* from public.pulse_streams st
    join public.pulse_accounts acc on acc.id = st.channel_id
    where st.status = 'live'
      and (st.title ilike v_like or st.category ilike v_like or acc.handle ilike v_like or acc.display_name ilike v_like
           or exists (select 1 from unnest(st.tags) as t(tag) where t.tag ilike v_like))
    order by st.viewers desc, st.started_at desc
    limit 20
  ) s;

  return public.pulse_ok(jsonb_build_object('channels', v_channels, 'streams', v_streams,
    'categories', public.pulse_category_stats(public.pulse_net_settings(), v_like)));
end;
$$;

-- browse.following [A] {} → { live: StreamCard[], offline: ChannelCard[] }
create or replace function public.pulse_act_browse_following(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_me public.pulse_accounts;
  v_live jsonb;
  v_offline jsonb;
begin
  perform public.pulse_server_row(p_server);
  v_me := public.pulse_account_of(p_server, p_actor);
  select coalesce(jsonb_agg(public.pulse_dto_stream(s) order by s.viewers desc, s.started_at desc), '[]'::jsonb) into v_live
  from public.pulse_streams s
  join public.pulse_follows f on f.channel_id = s.channel_id and f.follower_id = v_me.id
  where s.status = 'live';

  select coalesce(jsonb_agg(public.pulse_dto_card(a) order by a.last_live_at desc nulls last, a.handle), '[]'::jsonb)
    into v_offline
  from public.pulse_accounts a
  join public.pulse_follows f on f.channel_id = a.id and f.follower_id = v_me.id
  where not exists (select 1 from public.pulse_streams s where s.channel_id = a.id and s.status = 'live');

  return public.pulse_ok(jsonb_build_object('live', v_live, 'offline', v_offline));
end;
$$;

-- channel.get [A] { handle? | id? } → { channel: Channel, stream: StreamCard|null, past: PastStream[] (10) }
create or replace function public.pulse_act_channel_get(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_p jsonb := public.pulse_params(p_params);
  v_handle text := public.pulse_p_handle(v_p, 'handle', false);
  v_id uuid := public.pulse_p_uuid(v_p, 'id', false);
  v_ch public.pulse_accounts;
  v_me public.pulse_accounts;
  v_past jsonb;
begin
  perform public.pulse_server_row(p_server);
  v_me := public.pulse_account_of(p_server, p_actor);
  if v_id is not null then
    select a.* into v_ch from public.pulse_accounts a where a.id = v_id;
  elsif v_handle is not null then
    v_ch := public.pulse_account_by_handle(v_handle);
  else
    perform public.pulse_bad('params must include handle or id');
  end if;
  if v_ch.id is null then
    raise exception using message = 'not_found', detail = 'Channel not found';
  end if;
  select coalesce(jsonb_agg(public.pulse_dto_past(s) order by s.started_at desc), '[]'::jsonb) into v_past
  from (select st.* from public.pulse_streams st where st.channel_id = v_ch.id and st.status = 'ended'
        order by st.started_at desc limit 10) s;
  return public.pulse_ok(jsonb_build_object(
    'channel', public.pulse_dto_channel(v_ch, v_me.id),
    'stream', (select public.pulse_dto_stream(s) from public.pulse_streams s where s.channel_id = v_ch.id and s.status = 'live'),
    'past', v_past));
end;
$$;

-- -------------------------------------------------------------------------------------------------
-- Actions: follow, wallet, Sparks, subscriptions, cash out
-- -------------------------------------------------------------------------------------------------

-- follow.set [A] { channelId, follow, notify? } → { following, notify, followers }
create or replace function public.pulse_act_follow_set(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_p jsonb := public.pulse_params(p_params);
  v_channel_id uuid := public.pulse_p_uuid(v_p, 'channelId');
  v_follow boolean := public.pulse_p_bool(v_p, 'follow', true);
  v_notify boolean := public.pulse_p_bool(v_p, 'notify');
  v_set jsonb := public.pulse_net_settings();
  v_me public.pulse_accounts;
  v_ch public.pulse_accounts;
  v_row public.pulse_follows;
  v_first boolean;
  v_followers integer;
  v_fx jsonb := '[]'::jsonb;
  v_bonus bigint;
begin
  perform public.pulse_server_row(p_server);
  v_me := public.pulse_me(p_server, p_actor);
  v_ch := public.pulse_channel(v_channel_id);
  if v_ch.id = v_me.id then
    raise exception using message = 'self', detail = 'You cannot follow your own channel';
  end if;

  if v_follow then
    insert into public.pulse_follows (follower_id, channel_id, notify)
    values (v_me.id, v_ch.id, coalesce(v_notify, true))
    on conflict (follower_id, channel_id) do nothing
    returning * into v_row;
    if v_row.follower_id is not null then
      update public.pulse_accounts a set followers_count = a.followers_count + 1 where a.id = v_ch.id
      returning a.followers_count into v_followers;
      update public.pulse_streams s set new_followers = s.new_followers + 1 where s.channel_id = v_ch.id and s.status = 'live';
      v_bonus := greatest(0, floor(public.pulse_cfg_num(v_set, 'pointsFollowBonus', 50)))::bigint;
      insert into public.pulse_points as pt (account_id, channel_id, points, follow_bonus)
      values (v_me.id, v_ch.id, v_bonus, true)
      on conflict (account_id, channel_id) do update
        set points = pt.points + excluded.points, follow_bonus = true, updated_at = now()
        where not pt.follow_bonus
      returning true into v_first;
      if v_first then
        v_fx := public.pulse_announce(v_ch.id, v_me.id, v_me.server_id, 'follow', 'Followed the channel', null, null,
          'follow', jsonb_build_object('followers', v_followers),
          'follow', jsonb_build_object('actor', public.pulse_dto_mini(v_me.id), 'followers', v_followers))
          || public.pulse_fx_goals(v_ch.id);
      end if;
    else
      update public.pulse_follows f set notify = coalesce(v_notify, f.notify)
       where f.follower_id = v_me.id and f.channel_id = v_ch.id
      returning * into v_row;
    end if;
  else
    delete from public.pulse_follows f where f.follower_id = v_me.id and f.channel_id = v_ch.id
    returning * into v_row;
    if v_row.follower_id is not null then
      update public.pulse_accounts a set followers_count = greatest(0, a.followers_count - 1) where a.id = v_ch.id;
      v_fx := public.pulse_fx_goals(v_ch.id);
    end if;
    v_row := null;
  end if;

  select a.followers_count into v_followers from public.pulse_accounts a where a.id = v_ch.id;
  return public.pulse_ok(
    jsonb_build_object('following', v_follow, 'notify', coalesce(v_row.notify, false), 'followers', v_followers),
    jsonb_build_object('broadcast', v_fx));
end;
$$;

-- wallet.get [A] {} → { sparks, earnings, cashoutable, lifetimeEarnings, ledger (25), cashoutModes }
create or replace function public.pulse_act_wallet_get(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_me public.pulse_accounts;
  v_ledger jsonb;
begin
  perform public.pulse_server_row(p_server);
  v_me := public.pulse_me(p_server, p_actor);
  select coalesce(jsonb_agg(public.pulse_dto_ledger(l) order by l.id desc), '[]'::jsonb) into v_ledger
  from (select x.* from public.pulse_ledger x where x.account_id = v_me.id order by x.id desc limit 25) l;
  return public.pulse_ok(jsonb_build_object(
    'sparks', v_me.sparks, 'earnings', v_me.earnings, 'cashoutable', public.pulse_cashoutable(v_me.id, 'trusted'),
    'lifetimeEarnings', v_me.lifetime_earnings, 'ledger', v_ledger,
    'cashoutModes', jsonb_build_object('all', public.pulse_cashoutable(v_me.id, 'all'),
                                       'trusted', public.pulse_cashoutable(v_me.id, 'trusted'),
                                       'own', public.pulse_cashoutable(v_me.id, 'own'))));
end;
$$;

-- sparks.credit [S+A] { amount, reason, money?, note?, accountId? } → { sparks }
create or replace function public.pulse_act_sparks_credit(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_srv public.pulse_servers := public.pulse_server_row(p_server);
  v_p jsonb := public.pulse_params(p_params);
  v_amount bigint := public.pulse_p_int(v_p, 'amount', 1, 10000000);
  v_reason text := public.pulse_p_enum(v_p, 'reason', array['purchase', 'card', 'admin']);
  v_money numeric := public.pulse_p_num(v_p, 'money', 0, 1000000000000, false);
  v_note text := public.pulse_p_text(v_p, 'note', 200, false);
  v_target_id uuid := public.pulse_p_uuid(v_p, 'accountId', false);
  v_target public.pulse_accounts;
  v_row public.pulse_ledger;
begin
  perform public.pulse_actor_ref(p_actor);
  if v_target_id is not null then
    if v_reason <> 'admin' then
      perform public.pulse_bad('params.accountId is only allowed with reason "admin"');
    end if;
    select a.* into v_target from public.pulse_accounts a where a.id = v_target_id;
    if v_target.id is null then
      raise exception using message = 'not_found', detail = 'Account not found';
    end if;
    if v_target.server_id <> v_srv.id then
      raise exception using message = 'forbidden', detail = 'That account belongs to another server';
    end if;
  else
    v_target := public.pulse_me(p_server, p_actor);
  end if;
  perform public.pulse_lock_accounts(v_target.id);
  v_row := public.pulse_ledger_apply(v_target.id, v_reason, v_amount, 0, v_srv.id, null, null, v_note, v_money);
  return public.pulse_ok(jsonb_build_object('sparks', (select a.sparks from public.pulse_accounts a where a.id = v_target.id)));
end;
$$;

-- Banned words: network list + the channel's list, lower-case.
create or replace function public.pulse_banned_words(p_settings jsonb, p_chat_settings jsonb) returns text[]
language sql immutable security invoker set search_path = public as $$
  select array(select distinct w from unnest(public.pulse_cfg_words(p_settings, 'bannedWords')
                                             || public.pulse_cfg_words(coalesce(p_chat_settings, '{}'::jsonb), 'bannedWords')) as t(w)
               where w <> '')
$$;

-- Whole-word, case-insensitive pattern for one banned word.
create or replace function public.pulse_word_pattern(p_word text) returns text
language sql immutable security invoker set search_path = public as $$
  select '(?<![[:alnum:]_])' || regexp_replace(p_word, '([.*+?^${}()|\[\]\\/-])', '\\\1', 'g') || '(?![[:alnum:]_])'
$$;

create or replace function public.pulse_find_banned(p_text text, p_words text[]) returns text
language sql immutable security invoker set search_path = public as $$
  select w from unnest(coalesce(p_words, '{}'::text[])) as t(w)
  where p_text ~* public.pulse_word_pattern(w)
  limit 1
$$;

create or replace function public.pulse_mask_words(p_text text, p_words text[]) returns text
language plpgsql immutable security invoker set search_path = public as $$
declare
  v_out text := p_text;
  v_word text;
begin
  if v_out is null then
    return null;
  end if;
  foreach v_word in array coalesce(p_words, '{}'::text[]) loop
    v_out := regexp_replace(v_out, public.pulse_word_pattern(v_word), repeat('*', char_length(v_word)), 'gi');
  end loop;
  return v_out;
end;
$$;

-- sparks.cheer [A] { channelId, amount, message? } → { sparks }
create or replace function public.pulse_act_sparks_cheer(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_p jsonb := public.pulse_params(p_params);
  v_set jsonb := public.pulse_net_settings();
  v_max_len integer := least(500, greatest(1, floor(public.pulse_cfg_num(v_set, 'chatMaxLength', 300))))::integer;
  v_channel_id uuid := public.pulse_p_uuid(v_p, 'channelId');
  v_amount bigint := public.pulse_p_int(v_p, 'amount', 1, 1000000);
  v_message text := public.pulse_p_text(v_p, 'message', v_max_len, false, 1, 'empty', 'too_long');
  v_min bigint := greatest(1, floor(public.pulse_cfg_num(v_set, 'minCheer', 10)))::bigint;
  v_me public.pulse_accounts;
  v_ch public.pulse_accounts;
  v_masked text;
  v_fx jsonb;
begin
  perform public.pulse_server_row(p_server);
  v_me := public.pulse_me(p_server, p_actor);
  v_ch := public.pulse_channel(v_channel_id);
  if v_ch.id = v_me.id then
    raise exception using message = 'self', detail = 'You cannot cheer in your own channel';
  end if;
  if v_me.banned or (public.pulse_active_ban(v_ch.id, v_me.id)).channel_id is not null then
    raise exception using message = 'banned', detail = 'You are banned from this channel';
  end if;
  if v_amount < v_min then
    raise exception using message = 'min_cheer', detail = format('The smallest cheer is %s Sparks', v_min);
  end if;
  perform public.pulse_lock_accounts(v_me.id, v_ch.id);
  perform public.pulse_ledger_apply(v_me.id, 'cheer', -v_amount, 0, v_me.server_id, v_ch.id, null, null);
  perform public.pulse_ledger_apply(v_ch.id, 'cheer_earn', 0, floor(v_amount * public.pulse_revenue_share(v_set))::bigint,
                                    v_me.server_id, v_me.id, null, null);
  update public.pulse_streams s set sparks = s.sparks + v_amount where s.channel_id = v_ch.id and s.status = 'live';
  v_masked := public.pulse_mask_words(v_message, public.pulse_banned_words(v_set, v_ch.chat_settings));
  v_fx := public.pulse_announce(v_ch.id, v_me.id, v_me.server_id, 'sparks', coalesce(v_masked, ''), v_amount, null,
            'sparks', jsonb_build_object('amount', v_amount, 'message', v_masked),
            'sparks', jsonb_build_object('actor', public.pulse_dto_mini(v_me.id), 'amount', v_amount)
                      || case when v_masked is not null then jsonb_build_object('message', v_masked) else '{}'::jsonb end)
          || public.pulse_fx_goals(v_ch.id);
  return public.pulse_ok(jsonb_build_object('sparks', (select a.sparks from public.pulse_accounts a where a.id = v_me.id)),
                         jsonb_build_object('broadcast', v_fx));
end;
$$;

-- Buys / extends / gifts one subscription period. months += 1, streak resets when the previous
-- period ended more than 3 days ago, tier changes immediately. Caller holds the account locks.
create or replace function public.pulse_sub_extend(p_subscriber uuid, p_channel uuid, p_tier integer, p_auto_renew boolean,
  p_gifted_by uuid, p_days integer) returns public.pulse_subs
language plpgsql security invoker set search_path = public as $$
declare
  v_sub public.pulse_subs;
begin
  select s.* into v_sub from public.pulse_subs s
   where s.subscriber_id = p_subscriber and s.channel_id = p_channel for update;
  if v_sub.id is null then
    insert into public.pulse_subs (subscriber_id, channel_id, tier, months, streak, started_at, expires_at, auto_renew,
                                   gifted_by, founder)
    values (p_subscriber, p_channel, p_tier, 1, 1, now(), now() + make_interval(days => p_days),
            coalesce(p_auto_renew, p_gifted_by is null), p_gifted_by,
            (select count(*) from public.pulse_subs x where x.channel_id = p_channel) < 10)
    returning * into v_sub;
    return v_sub;
  end if;
  update public.pulse_subs s
     set tier = p_tier,
         months = s.months + 1,
         streak = case when s.expires_at < now() - interval '3 days' then 1 else s.streak + 1 end,
         started_at = case when s.expires_at < now() - interval '3 days' then now() else s.started_at end,
         expires_at = greatest(now(), s.expires_at) + make_interval(days => p_days),
         auto_renew = coalesce(p_auto_renew, case when p_gifted_by is not null then false else s.auto_renew end),
         gifted_by = p_gifted_by,
         ended_at = null
   where s.id = v_sub.id
  returning * into v_sub;
  return v_sub;
end;
$$;

-- sub.buy [A] { channelId, tier, autoRenew? } → { sub, sparks }
create or replace function public.pulse_act_sub_buy(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_p jsonb := public.pulse_params(p_params);
  v_set jsonb := public.pulse_net_settings();
  v_channel_id uuid := public.pulse_p_uuid(v_p, 'channelId');
  v_tier integer := public.pulse_p_int(v_p, 'tier', 1, 3);
  v_auto boolean := public.pulse_p_bool(v_p, 'autoRenew');
  v_days integer := greatest(1, floor(public.pulse_cfg_num(v_set, 'subDays', 30)))::integer;
  v_price bigint := public.pulse_sub_price(v_set, v_tier);
  v_me public.pulse_accounts;
  v_ch public.pulse_accounts;
  v_sub public.pulse_subs;
  v_fx jsonb;
  v_note text := format('Tier %s', v_tier);
begin
  perform public.pulse_server_row(p_server);
  v_me := public.pulse_me(p_server, p_actor);
  v_ch := public.pulse_channel(v_channel_id);
  if v_ch.id = v_me.id then
    raise exception using message = 'self', detail = 'You cannot subscribe to your own channel';
  end if;
  if v_me.banned or (public.pulse_active_ban(v_ch.id, v_me.id)).channel_id is not null then
    raise exception using message = 'banned', detail = 'You are banned from this channel';
  end if;
  perform public.pulse_lock_accounts(v_me.id, v_ch.id);
  perform public.pulse_ledger_apply(v_me.id, 'sub', -v_price, 0, v_me.server_id, v_ch.id, null, v_note);
  perform public.pulse_ledger_apply(v_ch.id, 'sub_earn', 0, floor(v_price * public.pulse_revenue_share(v_set))::bigint,
                                    v_me.server_id, v_me.id, null, v_note);
  v_sub := public.pulse_sub_extend(v_me.id, v_ch.id, v_tier, v_auto, null, v_days);
  perform public.pulse_recount_subs(v_ch.id);
  update public.pulse_streams s set new_subs = s.new_subs + 1 where s.channel_id = v_ch.id and s.status = 'live';
  v_fx := public.pulse_announce(v_ch.id, v_me.id, v_me.server_id, 'sub',
            case when v_sub.months > 1 then format('Resubscribed at Tier %s for %s months', v_tier, v_sub.months)
                 else format('Subscribed at Tier %s', v_tier) end,
            v_tier, jsonb_build_object('tier', v_tier, 'months', v_sub.months, 'streak', v_sub.streak),
            case when v_sub.months > 1 then 'resub' else 'sub' end,
            jsonb_build_object('tier', v_tier, 'months', v_sub.months, 'streak', v_sub.streak),
            'sub', jsonb_build_object('actor', public.pulse_dto_mini(v_me.id), 'tier', v_tier, 'months', v_sub.months,
                                      'streak', v_sub.streak))
          || public.pulse_fx_goals(v_ch.id);
  return public.pulse_ok(
    jsonb_build_object('sub', public.pulse_dto_sub(v_sub),
                       'sparks', (select a.sparks from public.pulse_accounts a where a.id = v_me.id)),
    jsonb_build_object('broadcast', v_fx));
end;
$$;

-- sub.gift [A] { channelId, tier, count, handle? } → { gifted: handles[], sparks }
create or replace function public.pulse_act_sub_gift(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_p jsonb := public.pulse_params(p_params);
  v_set jsonb := public.pulse_net_settings();
  v_channel_id uuid := public.pulse_p_uuid(v_p, 'channelId');
  v_tier integer := public.pulse_p_int(v_p, 'tier', 1, 3);
  v_count integer := public.pulse_p_int(v_p, 'count', 1, 100);
  v_handle text := public.pulse_p_handle(v_p, 'handle', false);
  v_max integer := greatest(1, floor(public.pulse_cfg_num(v_set, 'maxGiftCount', 20)))::integer;
  v_days integer := greatest(1, floor(public.pulse_cfg_num(v_set, 'subDays', 30)))::integer;
  v_price bigint := public.pulse_sub_price(v_set, v_tier);
  v_share numeric := public.pulse_revenue_share(v_set);
  v_me public.pulse_accounts;
  v_ch public.pulse_accounts;
  v_target public.pulse_accounts;
  v_recipients uuid[];
  v_rid uuid;
  v_handles jsonb := '[]'::jsonb;
  v_n integer;
  v_have bigint;
  v_note text := format('Tier %s gift', v_tier);
  v_fx jsonb;
begin
  perform public.pulse_server_row(p_server);
  v_me := public.pulse_me(p_server, p_actor);
  v_ch := public.pulse_channel(v_channel_id);
  if v_ch.id = v_me.id then
    raise exception using message = 'self', detail = 'You cannot gift subs in your own channel';
  end if;
  if v_me.banned or (public.pulse_active_ban(v_ch.id, v_me.id)).channel_id is not null then
    raise exception using message = 'banned', detail = 'You are banned from this channel';
  end if;
  if v_count > v_max then
    perform public.pulse_bad(format('You can gift at most %s subs at once', v_max));
  end if;

  if v_handle is not null then
    v_target := public.pulse_account_by_handle(v_handle);
    if v_target.id is null then
      raise exception using message = 'not_found', detail = 'No channel with that handle';
    end if;
    if v_target.id in (v_me.id, v_ch.id) or v_target.banned
       or (public.pulse_active_sub(v_target.id, v_ch.id)).id is not null
       or (public.pulse_active_ban(v_ch.id, v_target.id)).channel_id is not null then
      raise exception using message = 'no_recipients', detail = 'That account cannot receive a gift sub';
    end if;
    v_recipients := array[v_target.id];
  else
    select coalesce(array_agg(c.id), '{}') into v_recipients
    from (
      select a.id from public.pulse_accounts a
      where a.id in (
          select ch.sender_id from public.pulse_chat ch
          where ch.channel_id = v_ch.id and ch.kind = 'chat' and ch.created_at > now() - interval '15 minutes'
          union
          select pt.account_id from public.pulse_points pt
          where pt.channel_id = v_ch.id and pt.last_watch_at > now() - interval '15 minutes')
        and a.id <> v_me.id and a.id <> v_ch.id and not a.banned
        and not exists (select 1 from public.pulse_subs s
                        where s.subscriber_id = a.id and s.channel_id = v_ch.id and s.expires_at > now())
        and not exists (select 1 from public.pulse_bans b
                        where b.channel_id = v_ch.id and b.account_id = a.id and (b.until is null or b.until > now()))
      order by random()
      limit v_count
    ) c;
  end if;
  v_n := coalesce(array_length(v_recipients, 1), 0);
  if v_n = 0 then
    raise exception using message = 'no_recipients', detail = 'Nobody active in this channel can receive a gift sub right now';
  end if;

  perform public.pulse_lock_accounts(v_me.id, v_ch.id);
  select a.sparks into v_have from public.pulse_accounts a where a.id = v_me.id;
  if v_have < v_price * v_n then
    raise exception using message = 'insufficient_sparks', detail = format('You need %s more Sparks', v_price * v_n - v_have);
  end if;
  foreach v_rid in array v_recipients loop
    perform public.pulse_ledger_apply(v_me.id, 'gift', -v_price, 0, v_me.server_id, v_ch.id, v_rid::text, v_note);
    perform public.pulse_ledger_apply(v_ch.id, 'gift_earn', 0, floor(v_price * v_share)::bigint, v_me.server_id, v_me.id,
                                      v_rid::text, v_note);
    perform public.pulse_sub_extend(v_rid, v_ch.id, v_tier, false, v_me.id, v_days);
    v_handles := v_handles || to_jsonb((select a.handle from public.pulse_accounts a where a.id = v_rid));
  end loop;
  perform public.pulse_recount_subs(v_ch.id);
  update public.pulse_streams s set new_subs = s.new_subs + v_n where s.channel_id = v_ch.id and s.status = 'live';
  v_fx := public.pulse_announce(v_ch.id, v_me.id, v_me.server_id, 'gift',
            format('Gifted %s Tier %s sub%s', v_n, v_tier, case when v_n = 1 then '' else 's' end),
            v_n, jsonb_build_object('tier', v_tier, 'count', v_n, 'recipients', v_handles),
            'gift', jsonb_build_object('tier', v_tier, 'count', v_n, 'recipients', v_handles),
            'gift', jsonb_build_object('actor', public.pulse_dto_mini(v_me.id), 'tier', v_tier, 'count', v_n,
                                       'recipients', v_handles))
          || public.pulse_fx_goals(v_ch.id);
  return public.pulse_ok(
    jsonb_build_object('gifted', v_handles, 'sparks', (select a.sparks from public.pulse_accounts a where a.id = v_me.id)),
    jsonb_build_object('broadcast', v_fx));
end;
$$;

-- sub.cancel [A] { channelId } → { sub } (stops auto-renew; the period runs out)
create or replace function public.pulse_act_sub_cancel(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_p jsonb := public.pulse_params(p_params);
  v_channel_id uuid := public.pulse_p_uuid(v_p, 'channelId');
  v_me public.pulse_accounts;
  v_sub public.pulse_subs;
begin
  perform public.pulse_server_row(p_server);
  v_me := public.pulse_me(p_server, p_actor);
  update public.pulse_subs s set auto_renew = false
   where s.subscriber_id = v_me.id and s.channel_id = v_channel_id and s.expires_at > now()
  returning * into v_sub;
  if v_sub.id is null then
    raise exception using message = 'not_found', detail = 'You are not subscribed to this channel';
  end if;
  return public.pulse_ok(jsonb_build_object('sub', public.pulse_dto_sub(v_sub)));
end;
$$;

-- subs.mine [A] {} → { subs: [ChannelCard & { sub }] }
create or replace function public.pulse_act_subs_mine(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_me public.pulse_accounts;
  v_subs jsonb;
begin
  perform public.pulse_server_row(p_server);
  v_me := public.pulse_me(p_server, p_actor);
  select coalesce(jsonb_agg(public.pulse_dto_card(a) || jsonb_build_object('sub', public.pulse_dto_sub(s))
                            order by s.expires_at), '[]'::jsonb) into v_subs
  from public.pulse_subs s
  join public.pulse_accounts a on a.id = s.channel_id
  where s.subscriber_id = v_me.id and s.expires_at > now();
  return public.pulse_ok(jsonb_build_object('subs', v_subs));
end;
$$;

-- cashout.request [S+A] { amount, mode } → { txId, amount, earnings, cashoutable }
create or replace function public.pulse_act_cashout_request(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_srv public.pulse_servers := public.pulse_server_row(p_server);
  v_p jsonb := public.pulse_params(p_params);
  v_amount bigint := public.pulse_p_int(v_p, 'amount', 1, 10000000);
  v_mode text := public.pulse_p_enum(v_p, 'mode', array['all', 'trusted', 'own']);
  v_min bigint := greatest(1, floor(public.pulse_cfg_num(public.pulse_net_settings(), 'minCashout', 1)))::bigint;
  v_me public.pulse_accounts;
  v_available bigint;
  v_row public.pulse_ledger;
begin
  v_me := public.pulse_me(p_server, p_actor, true);
  if v_amount < v_min then
    raise exception using message = 'min_cashout', detail = format('The smallest cash out is %s', v_min);
  end if;
  v_available := public.pulse_cashoutable(v_me.id, v_mode);
  if v_amount > v_available then
    raise exception using message = 'insufficient_earnings', detail = format('You can cash out %s right now', v_available);
  end if;
  v_row := public.pulse_ledger_apply(v_me.id, 'cashout', 0, -v_amount, v_srv.id, null, null, 'Cash out (' || v_mode || ')');
  select a.* into v_me from public.pulse_accounts a where a.id = v_me.id;
  return public.pulse_ok(jsonb_build_object('txId', v_row.id::text, 'amount', v_amount, 'earnings', v_me.earnings,
                                            'cashoutable', public.pulse_cashoutable(v_me.id, v_mode)));
end;
$$;

-- cashout.refund [S+A] { txId } → { earnings } (the game could not pay; puts the earnings back once)
create or replace function public.pulse_act_cashout_refund(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_p jsonb := public.pulse_params(p_params);
  v_raw text := public.pulse_p_text(v_p, 'txId', 64);
  v_me public.pulse_accounts;
  v_tx public.pulse_ledger;
begin
  perform public.pulse_server_row(p_server);
  v_me := public.pulse_me(p_server, p_actor, true);
  if v_raw ~ '^[1-9][0-9]{0,17}$' then
    select l.* into v_tx from public.pulse_ledger l
     where l.id = v_raw::bigint and l.account_id = v_me.id and l.kind = 'cashout';
  elsif v_raw !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    perform public.pulse_bad('params.txId must be a transaction id');
  end if;
  if v_tx.id is null then
    raise exception using message = 'not_found', detail = 'Cash out not found';
  end if;
  if exists (select 1 from public.pulse_ledger l where l.kind = 'cashout_refund' and l.ref = v_tx.id::text) then
    raise exception using message = 'already_refunded', detail = 'That cash out was already refunded';
  end if;
  perform public.pulse_ledger_apply(v_me.id, 'cashout_refund', 0, -v_tx.earnings, v_tx.server_id, null, v_tx.id::text,
                                    'Refund of cash out #' || v_tx.id::text);
  return public.pulse_ok(jsonb_build_object('earnings', (select a.earnings from public.pulse_accounts a where a.id = v_me.id)));
end;
$$;

-- -------------------------------------------------------------------------------------------------
-- Actions: streams
-- -------------------------------------------------------------------------------------------------

-- quality = { width, height, fps, tier, bitrate?, filter? }
create or replace function public.pulse_check_quality(p_val jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_in jsonb := case when jsonb_typeof(p_val) = 'array' and jsonb_array_length(p_val) = 0 then '{}'::jsonb else p_val end;
  v_out jsonb;
  v_filter text;
begin
  if jsonb_typeof(v_in) <> 'object' then
    perform public.pulse_bad('params.quality must be an object');
  end if;
  v_out := jsonb_build_object(
    'width', public.pulse_p_int(v_in, 'width', 16, 7680),
    'height', public.pulse_p_int(v_in, 'height', 16, 7680),
    'fps', public.pulse_p_int(v_in, 'fps', 1, 120),
    'tier', public.pulse_p_int(v_in, 'tier', 0, 3, false, 0));
  if v_in ? 'bitrate' and v_in -> 'bitrate' <> 'null' then
    v_out := v_out || jsonb_build_object('bitrate', public.pulse_p_int(v_in, 'bitrate', 50, 100000));
  end if;
  v_filter := public.pulse_p_text(v_in, 'filter', 24, false);
  if v_filter is not null then
    if v_filter !~ '^[a-z0-9_-]+$' then
      perform public.pulse_bad('params.quality.filter must be a filter name');
    end if;
    v_out := v_out || jsonb_build_object('filter', v_filter);
  end if;
  return v_out;
end;
$$;

create or replace function public.pulse_check_category(p_settings jsonb, p_category text) returns text
language plpgsql stable security invoker set search_path = public as $$
declare
  v_cat text := lower(btrim(coalesce(p_category, '')));
begin
  if v_cat !~ '^[a-z0-9][a-z0-9_-]{0,39}$' or public.pulse_category(p_settings, v_cat) is null then
    perform public.pulse_bad(format('Unknown category "%s"', left(v_cat, 40)));
  end if;
  return v_cat;
end;
$$;

-- The caller's own stream, locked. not_found / forbidden otherwise.
create or replace function public.pulse_own_stream(p_stream uuid, p_me uuid) returns public.pulse_streams
language plpgsql security invoker set search_path = public as $$
declare
  v_row public.pulse_streams;
begin
  select s.* into v_row from public.pulse_streams s where s.id = p_stream for update;
  if v_row.id is null then
    raise exception using message = 'not_found', detail = 'Stream not found';
  end if;
  if v_row.channel_id <> p_me then
    raise exception using message = 'forbidden', detail = 'That is not your stream';
  end if;
  return v_row;
end;
$$;

-- stream.start [S+A] { title, category, tags, language, mature, scene, vertical, quality, micTier }
--   → { stream, livekit } (fx: createRoom + publisher token; ends the previous live stream)
create or replace function public.pulse_act_stream_start(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_srv public.pulse_servers := public.pulse_server_row(p_server);
  v_p jsonb := public.pulse_params(p_params);
  v_set jsonb := public.pulse_net_settings();
  v_title text := public.pulse_p_text(v_p, 'title', 120, true, 1, 'title_invalid', 'title_invalid');
  v_category text := public.pulse_check_category(v_set, public.pulse_p_text(v_p, 'category', 40));
  v_tags text[] := case when v_p ? 'tags' and v_p -> 'tags' <> 'null'
                        then public.pulse_check_tags(v_p -> 'tags', 'params.tags', 6) else '{}'::text[] end;
  v_language text := case when v_p ? 'language' and v_p -> 'language' <> 'null'
                          then public.pulse_check_language(v_p -> 'language', 'params.language') else 'en' end;
  v_mature boolean := public.pulse_p_bool(v_p, 'mature', false, false);
  v_scene text := public.pulse_p_enum(v_p, 'scene', array['gameplay', 'tripod', 'handheld', 'phone', 'orbit'], false, 'gameplay');
  v_vertical boolean := public.pulse_p_bool(v_p, 'vertical', false, false);
  v_quality jsonb := case when v_p ? 'quality' and v_p -> 'quality' <> 'null'
                          then public.pulse_check_quality(v_p -> 'quality')
                          else '{"width":1280,"height":720,"fps":30,"tier":0}'::jsonb end;
  v_mic integer := public.pulse_p_int(v_p, 'micTier', 0, 3, false, 0);
  v_me public.pulse_accounts;
  v_old public.pulse_streams;
  v_new public.pulse_streams;
  v_broadcast jsonb := '[]'::jsonb;
  v_delete text;
begin
  v_me := public.pulse_me(p_server, p_actor, true);
  if v_me.banned then
    raise exception using message = 'banned', detail = 'Your channel is banned from the network';
  end if;
  select s.* into v_old from public.pulse_streams s where s.channel_id = v_me.id and s.status = 'live' for update;
  if v_old.id is not null then
    v_old := public.pulse_stream_finish(v_old.id, 'replaced');
    v_broadcast := jsonb_build_array(public.pulse_fx_stream_end(v_old));
    v_delete := v_old.room;
  end if;
  insert into public.pulse_streams (channel_id, server_id, title, category, tags, language, mature, scene, vertical,
                                    quality, mic_tier)
  values (v_me.id, v_me.server_id, v_title, v_category, v_tags, v_language, v_mature, v_scene, v_vertical, v_quality, v_mic)
  returning * into v_new;
  update public.pulse_accounts a set total_streams = a.total_streams + 1, last_live_at = now() where a.id = v_me.id;
  return public.pulse_ok(
    jsonb_build_object('stream', public.pulse_dto_stream(v_new)),
    jsonb_build_object(
      'createRoom', jsonb_build_object('name', v_new.room, 'emptyTimeout', 600, 'maxParticipants', 0),
      'token', jsonb_build_object('room', v_new.room, 'identity', 'ch_' || v_me.id::text, 'name', v_me.display_name,
                                  'publish', true, 'ttl', 43200,
                                  'metadata', jsonb_build_object('role', 'broadcaster', 'channelId', v_me.id,
                                                                 'streamId', v_new.id, 'handle', v_me.handle)),
      'broadcast', v_broadcast,
      'deleteRoom', v_delete));
end;
$$;

-- stream.update [O] { streamId, title?, category?, tags?, mature?, scene?, vertical?, quality? } → { stream }
create or replace function public.pulse_act_stream_update(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_p jsonb := public.pulse_params(p_params);
  v_set jsonb := public.pulse_net_settings();
  v_stream_id uuid := public.pulse_p_uuid(v_p, 'streamId');
  v_me public.pulse_accounts;
  v_row public.pulse_streams;
begin
  perform public.pulse_server_row(p_server);
  v_me := public.pulse_me(p_server, p_actor);
  if not (v_p ?| array['title', 'category', 'tags', 'mature', 'scene', 'vertical', 'quality']) then
    perform public.pulse_bad('params must include at least one of: title, category, tags, mature, scene, vertical, quality');
  end if;
  v_row := public.pulse_own_stream(v_stream_id, v_me.id);
  if v_row.status <> 'live' then
    raise exception using message = 'offline', detail = 'This stream has ended';
  end if;
  update public.pulse_streams s set
    title = coalesce(public.pulse_p_text(v_p, 'title', 120, false, 1, 'title_invalid', 'title_invalid'), s.title),
    category = case when v_p ? 'category' and v_p -> 'category' <> 'null'
                    then public.pulse_check_category(v_set, public.pulse_p_text(v_p, 'category', 40)) else s.category end,
    tags = case when v_p ? 'tags' and v_p -> 'tags' <> 'null'
                then public.pulse_check_tags(v_p -> 'tags', 'params.tags', 6) else s.tags end,
    mature = coalesce(public.pulse_p_bool(v_p, 'mature'), s.mature),
    scene = coalesce(public.pulse_p_enum(v_p, 'scene', array['gameplay', 'tripod', 'handheld', 'phone', 'orbit'], false), s.scene),
    vertical = coalesce(public.pulse_p_bool(v_p, 'vertical'), s.vertical),
    quality = case when v_p ? 'quality' and v_p -> 'quality' <> 'null'
                   then public.pulse_check_quality(v_p -> 'quality') else s.quality end
  where s.id = v_row.id
  returning * into v_row;
  return public.pulse_ok(
    jsonb_build_object('stream', public.pulse_dto_stream(v_row)),
    jsonb_build_object('broadcast', jsonb_build_array(public.pulse_fx_event(v_row.room, 'stream_update', v_row.channel_id,
      jsonb_build_object('stream', public.pulse_dto_stream(v_row))))));
end;
$$;

create or replace function public.pulse_stream_stats(s public.pulse_streams) returns jsonb
language sql stable security invoker set search_path = public as $$
  select jsonb_build_object('viewers', s.viewers, 'peak', s.peak_viewers, 'followers', s.new_followers, 'subs', s.new_subs,
    'sparks', s.sparks, 'chatters', s.chatters,
    'uptime', floor(extract(epoch from coalesce(s.ended_at, now()) - s.started_at))::bigint)
$$;

-- stream.heartbeat [O] { streamId, viewers, health? } → { status, reason?, stats }
create or replace function public.pulse_act_stream_heartbeat(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_p jsonb := public.pulse_params(p_params);
  v_stream_id uuid := public.pulse_p_uuid(v_p, 'streamId');
  v_viewers integer := public.pulse_p_int(v_p, 'viewers', 0, 10000000);
  v_health jsonb;
  v_me public.pulse_accounts;
  v_row public.pulse_streams;
begin
  perform public.pulse_server_row(p_server);
  v_me := public.pulse_me(p_server, p_actor);
  if v_p ? 'health' and v_p -> 'health' <> 'null' then
    if jsonb_typeof(v_p -> 'health') = 'array' and jsonb_array_length(v_p -> 'health') = 0 then
      v_health := '{}'::jsonb;
    elsif jsonb_typeof(v_p -> 'health') <> 'object' then
      perform public.pulse_bad('params.health must be an object');
    else
      v_health := jsonb_strip_nulls(jsonb_build_object(
        'bitrate', public.pulse_p_num(v_p -> 'health', 'bitrate', 0, 1000000, false),
        'fps', public.pulse_p_num(v_p -> 'health', 'fps', 0, 240, false),
        'packetLoss', public.pulse_p_num(v_p -> 'health', 'packetLoss', 0, 100, false)));
    end if;
  end if;
  v_row := public.pulse_own_stream(v_stream_id, v_me.id);
  if v_row.status = 'live' and v_me.banned then
    v_row := public.pulse_stream_finish(v_row.id, 'banned');
    return public.pulse_ok(
      jsonb_build_object('status', 'ended', 'reason', v_row.end_reason, 'stats', public.pulse_stream_stats(v_row)),
      jsonb_build_object('broadcast', jsonb_build_array(public.pulse_fx_stream_end(v_row)), 'deleteRoom', v_row.room));
  end if;
  if v_row.status <> 'live' then
    return public.pulse_ok(jsonb_build_object('status', 'ended', 'reason', v_row.end_reason,
                                              'stats', public.pulse_stream_stats(v_row)));
  end if;
  update public.pulse_streams s
     set last_heartbeat = now(), viewers = v_viewers, peak_viewers = greatest(s.peak_viewers, v_viewers),
         viewer_sum = s.viewer_sum + v_viewers, viewer_samples = s.viewer_samples + 1,
         health = coalesce(v_health, s.health)
   where s.id = v_row.id
  returning * into v_row;
  return public.pulse_ok(jsonb_build_object('status', 'live', 'stats', public.pulse_stream_stats(v_row)));
end;
$$;

-- stream.end [O] { streamId, reason? } → { summary: PastStream } (broadcast stream_end, deleteRoom)
create or replace function public.pulse_act_stream_end(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_p jsonb := public.pulse_params(p_params);
  v_stream_id uuid := public.pulse_p_uuid(v_p, 'streamId');
  v_reason text := coalesce(public.pulse_p_text(v_p, 'reason', 40, false), 'ended');
  v_me public.pulse_accounts;
  v_row public.pulse_streams;
  v_fx jsonb;
begin
  perform public.pulse_server_row(p_server);
  v_me := public.pulse_me(p_server, p_actor);
  v_row := public.pulse_own_stream(v_stream_id, v_me.id);
  if v_row.status = 'live' then
    v_row := public.pulse_stream_finish(v_row.id, v_reason);
    v_fx := jsonb_build_object('broadcast', jsonb_build_array(public.pulse_fx_stream_end(v_row)), 'deleteRoom', v_row.room);
  end if;
  return public.pulse_ok(jsonb_build_object('summary', public.pulse_dto_past(v_row)), v_fx);
end;
$$;

-- stream.watch [A] { streamId } → { stream, livekit (fx token), chat (50, oldest first), poll, goals, channel }
create or replace function public.pulse_act_stream_watch(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_p jsonb := public.pulse_params(p_params);
  v_stream_id uuid := public.pulse_p_uuid(v_p, 'streamId');
  v_me public.pulse_accounts;
  v_ch public.pulse_accounts;
  v_row public.pulse_streams;
  v_poll public.pulse_polls;
  v_chat jsonb;
  v_identity text;
begin
  perform public.pulse_server_row(p_server);
  v_me := public.pulse_account_of(p_server, p_actor);
  select s.* into v_row from public.pulse_streams s where s.id = v_stream_id;
  if v_row.id is null then
    raise exception using message = 'not_found', detail = 'Stream not found';
  end if;
  if v_row.status <> 'live' then
    raise exception using message = 'offline', detail = 'This stream has ended';
  end if;
  select a.* into v_ch from public.pulse_accounts a where a.id = v_row.channel_id;
  select coalesce(jsonb_agg(public.pulse_dto_chat(c) order by c.id), '[]'::jsonb) into v_chat
  from (select x.* from public.pulse_chat x where x.channel_id = v_ch.id and not x.deleted order by x.id desc limit 50) c;
  select p.* into v_poll from public.pulse_polls p
   where p.channel_id = v_ch.id and p.status = 'open' and p.ends_at > now()
   order by p.created_at desc limit 1;
  v_identity := case when v_me.id is not null then 'v_' || v_me.id::text || '_' || public.pulse_rand_hex(4)
                     else 'v_anon_' || public.pulse_rand_hex(8) end;
  return public.pulse_ok(
    jsonb_build_object(
      'stream', public.pulse_dto_stream(v_row),
      'chat', v_chat,
      'poll', case when v_poll.id is null then null else public.pulse_dto_poll(v_poll, v_me.id) end,
      'goals', public.pulse_dto_goals(v_ch),
      'channel', public.pulse_dto_channel(v_ch, v_me.id)),
    jsonb_build_object('token', jsonb_build_object(
      'room', v_row.room, 'identity', v_identity,
      'name', coalesce(v_me.display_name, public.pulse_actor_name(p_actor)),
      'publish', false, 'ttl', 21600,
      'metadata', jsonb_build_object('role', 'viewer', 'accountId', v_me.id, 'handle', v_me.handle))));
end;
$$;

-- points.tick [S] { viewers: [{ ref, streamId }] } → { awarded: [{ ref, channelId, points, total }] }
-- Each viewer earns pointsPerMinute per minute since their last tick in that channel (first tick and
-- gaps over 10 minutes count as one minute, at most 10 minutes per tick), x pointsSubMultiplier when
-- subscribed. Broadcasters do not earn in their own channel.
create or replace function public.pulse_act_points_tick(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_srv public.pulse_servers := public.pulse_server_row(p_server);
  v_p jsonb := public.pulse_params(p_params);
  v_set jsonb := public.pulse_net_settings();
  v_ppm numeric := greatest(0, public.pulse_cfg_num(v_set, 'pointsPerMinute', 10));
  v_mult numeric := greatest(0, public.pulse_cfg_num(v_set, 'pointsSubMultiplier', 1.2));
  v_item jsonb;
  v_idx integer := 0;
  v_ref text;
  v_stream_id uuid;
  v_acc public.pulse_accounts;
  v_stream public.pulse_streams;
  v_pt public.pulse_points;
  v_minutes integer;
  v_award bigint;
  v_out jsonb := '[]'::jsonb;
begin
  if jsonb_typeof(v_p -> 'viewers') <> 'array' then
    perform public.pulse_bad('params.viewers must be an array');
  end if;
  if jsonb_array_length(v_p -> 'viewers') > 2000 then
    perform public.pulse_bad('params.viewers must have at most 2000 items');
  end if;
  for v_item in select e from jsonb_array_elements(v_p -> 'viewers') as t(e) loop
    if jsonb_typeof(v_item) <> 'object' then
      perform public.pulse_bad(format('params.viewers[%s] must be an object', v_idx));
    end if;
    v_ref := public.pulse_p_text(v_item, 'ref', 128);
    if v_ref ~ '[[:space:]]' then
      perform public.pulse_bad(format('params.viewers[%s].ref must not contain spaces', v_idx));
    end if;
    v_stream_id := public.pulse_p_uuid(v_item, 'streamId');
    v_idx := v_idx + 1;

    select a.* into v_acc from public.pulse_accounts a where a.server_id = v_srv.id and a.ref = v_ref;
    continue when v_acc.id is null or v_acc.banned;
    select s.* into v_stream from public.pulse_streams s where s.id = v_stream_id and s.status = 'live';
    continue when v_stream.id is null or v_stream.channel_id = v_acc.id;

    insert into public.pulse_points (account_id, channel_id) values (v_acc.id, v_stream.channel_id)
    on conflict (account_id, channel_id) do nothing;
    select pt.* into v_pt from public.pulse_points pt
     where pt.account_id = v_acc.id and pt.channel_id = v_stream.channel_id for update;
    v_minutes := case when v_pt.last_watch_at is null or v_pt.last_watch_at < now() - interval '10 minutes' then 1
                      else least(10, floor((extract(epoch from now() - v_pt.last_watch_at) + 5) / 60))::integer end;
    continue when v_minutes < 1;
    v_award := round(v_ppm * v_minutes
                     * case when (public.pulse_active_sub(v_acc.id, v_stream.channel_id)).id is not null then v_mult else 1 end)::bigint;
    update public.pulse_points pt
       set points = pt.points + v_award, watch_minutes = pt.watch_minutes + v_minutes, last_watch_at = now(), updated_at = now()
     where pt.account_id = v_acc.id and pt.channel_id = v_stream.channel_id
    returning * into v_pt;
    v_out := v_out || jsonb_build_array(jsonb_build_object('ref', v_ref, 'channelId', v_stream.channel_id,
                                                           'points', v_award, 'total', v_pt.points));
  end loop;
  return public.pulse_ok(jsonb_build_object('awarded', v_out));
end;
$$;

-- -------------------------------------------------------------------------------------------------
-- Actions: chat and moderation
-- -------------------------------------------------------------------------------------------------

-- A URL or a bare domain with a common TLD.
create or replace function public.pulse_has_link(p_text text) returns boolean
language sql immutable security invoker set search_path = public as $$
  select p_text ~* ('(https?://|www\.|(?<![[:alnum:]_@.-])[a-z0-9-]{2,63}(\.[a-z0-9-]{1,63})*\.'
                    || '(com|net|org|gg|tv|io|me|co|app|dev|xyz|ly|be|gl|to|link|live|info|biz|us|uk|de|fr|ru|nl|eu|ca|au'
                    || '|gov|edu|shop|store|site|online|stream|club|fun|gift|ink|lol)(?![[:alnum:]_-]))')
$$;

-- A message made only of :emote: tokens.
create or replace function public.pulse_is_emote_only(p_text text) returns boolean
language sql immutable security invoker set search_path = public as $$
  select p_text ~ '^[[:space:]]*(:[A-Za-z0-9_+-]{1,32}:[[:space:]]*)+$'
$$;

create or replace function public.pulse_room_of(p_channel uuid) returns text
language sql stable security invoker set search_path = public as $$
  select s.room from public.pulse_streams s where s.channel_id = p_channel and s.status = 'live'
$$;

-- [event] for the channel's live room, or [] when offline.
create or replace function public.pulse_fx_room_event(p_channel uuid, p_type text, p_data jsonb) returns jsonb
language sql stable security invoker set search_path = public as $$
  select coalesce((select jsonb_build_array(public.pulse_fx_event(s.room, p_type, p_channel, p_data))
                   from public.pulse_streams s where s.channel_id = p_channel and s.status = 'live'), '[]'::jsonb)
$$;

-- chat.send [A] { channelId, body } → { message }
create or replace function public.pulse_act_chat_send(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_p jsonb := public.pulse_params(p_params);
  v_set jsonb := public.pulse_net_settings();
  v_max_len integer := least(500, greatest(1, floor(public.pulse_cfg_num(v_set, 'chatMaxLength', 300))))::integer;
  v_channel_id uuid := public.pulse_p_uuid(v_p, 'channelId');
  v_body text := public.pulse_p_text(v_p, 'body', v_max_len, true, 1, 'empty', 'too_long');
  v_me public.pulse_accounts;
  v_ch public.pulse_accounts;
  v_stream public.pulse_streams;
  v_ban public.pulse_bans;
  v_cs jsonb;
  v_privileged boolean;
  v_slow integer;
  v_followers_only integer;
  v_last timestamptz;
  v_wait integer;
  v_since timestamptz;
  v_words text[];
  v_first boolean;
  v_msg public.pulse_chat;
  v_dto jsonb;
begin
  perform public.pulse_server_row(p_server);
  v_me := public.pulse_me(p_server, p_actor);
  v_ch := public.pulse_channel(v_channel_id);
  if v_me.banned then
    raise exception using message = 'banned', detail = 'Your account is banned from the network';
  end if;
  v_ban := public.pulse_active_ban(v_ch.id, v_me.id);
  if v_ban.channel_id is not null and v_ban.until is null then
    raise exception using message = 'banned', detail = 'You are banned from this chat';
  end if;
  if v_ban.channel_id is not null then
    return public.pulse_err('timeout', format('You are timed out until %s UTC',
             to_char(v_ban.until at time zone 'UTC', 'HH24:MI:SS')), jsonb_build_object('until', public.pulse_iso(v_ban.until)));
  end if;
  v_stream := public.pulse_live_stream(v_ch.id);
  if v_stream.id is null then
    raise exception using message = 'offline', detail = 'This channel is offline';
  end if;

  v_cs := public.pulse_default_chat_settings() || v_ch.chat_settings;
  v_privileged := v_me.id = v_ch.id or public.pulse_is_mod(v_ch.id, v_me.id);
  if not v_privileged then
    v_slow := floor(public.pulse_cfg_num(v_cs, 'slowMode', 0))::integer;
    if v_slow > 0 then
      select max(c.created_at) into v_last from public.pulse_chat c
       where c.channel_id = v_ch.id and c.sender_id = v_me.id and c.kind = 'chat';
      if v_last is not null and v_last > now() - make_interval(secs => v_slow) then
        v_wait := greatest(1, ceil(v_slow - extract(epoch from now() - v_last)))::integer;
        return public.pulse_err('slow', format('Slow mode is on. Wait %s s.', v_wait), jsonb_build_object('wait', v_wait));
      end if;
    end if;
    v_followers_only := floor(public.pulse_cfg_num(v_cs, 'followersOnly', -1))::integer;
    if v_followers_only >= 0 then
      select f.created_at into v_since from public.pulse_follows f where f.follower_id = v_me.id and f.channel_id = v_ch.id;
      if v_since is null then
        raise exception using message = 'followers_only', detail = 'Only followers can chat';
      elsif v_since > now() - make_interval(mins => v_followers_only) then
        raise exception using message = 'followers_only',
          detail = format('Only followers of at least %s minutes can chat', v_followers_only);
      end if;
    end if;
    if (v_cs ->> 'subsOnly') = 'true' and (public.pulse_active_sub(v_me.id, v_ch.id)).id is null then
      raise exception using message = 'subs_only', detail = 'Only subscribers can chat';
    end if;
    if (v_cs ->> 'emoteOnly') = 'true' and not public.pulse_is_emote_only(v_body) then
      raise exception using message = 'emote_only', detail = 'Only emotes are allowed';
    end if;
    if (v_cs ->> 'linksAllowed') is distinct from 'true' and public.pulse_has_link(v_body) then
      raise exception using message = 'links', detail = 'Links are not allowed in this chat';
    end if;
  end if;
  v_words := case when v_me.id = v_ch.id then public.pulse_cfg_words(v_set, 'bannedWords')
                  else public.pulse_banned_words(v_set, v_cs) end;
  if public.pulse_find_banned(v_body, v_words) is not null then
    raise exception using message = 'filtered', detail = 'Your message contains a blocked word';
  end if;

  v_first := not exists (select 1 from public.pulse_chat c
                         where c.stream_id = v_stream.id and c.sender_id = v_me.id and c.kind = 'chat');
  v_msg := public.pulse_chat_add(v_ch.id, v_me.id, v_me.server_id, 'chat', v_body, null, null);
  update public.pulse_streams s
     set chat_messages = s.chat_messages + 1, chatters = s.chatters + case when v_first then 1 else 0 end
   where s.id = v_stream.id;
  v_dto := public.pulse_dto_chat(v_msg);
  return public.pulse_ok(jsonb_build_object('message', v_dto),
                         jsonb_build_object('broadcast', jsonb_build_array(public.pulse_fx_chat(v_stream.room, v_dto))));
end;
$$;

-- chat.history [A] { channelId, limit? } → { messages } (oldest first)
create or replace function public.pulse_act_chat_history(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_p jsonb := public.pulse_params(p_params);
  v_ch public.pulse_accounts;
  v_limit integer := public.pulse_p_int(v_p, 'limit', 1, 100, false, 50);
  v_messages jsonb;
begin
  perform public.pulse_server_row(p_server);
  perform public.pulse_actor_ref(p_actor);
  v_ch := public.pulse_channel(public.pulse_p_uuid(v_p, 'channelId'));
  select coalesce(jsonb_agg(public.pulse_dto_chat(c) order by c.id), '[]'::jsonb) into v_messages
  from (select x.* from public.pulse_chat x where x.channel_id = v_ch.id and not x.deleted order by x.id desc limit v_limit) c;
  return public.pulse_ok(jsonb_build_object('messages', v_messages));
end;
$$;

-- chat.delete [M] { channelId, messageId } → {} (broadcast chat_delete)
create or replace function public.pulse_act_chat_delete(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_p jsonb := public.pulse_params(p_params);
  v_channel_id uuid := public.pulse_p_uuid(v_p, 'channelId');
  v_message_id bigint := public.pulse_p_bigid(v_p, 'messageId');
  v_me public.pulse_accounts;
  v_msg public.pulse_chat;
begin
  perform public.pulse_server_row(p_server);
  v_me := public.pulse_me(p_server, p_actor);
  perform public.pulse_channel(v_channel_id);
  perform public.pulse_require_mod(v_channel_id, v_me.id);
  select c.* into v_msg from public.pulse_chat c where c.id = v_message_id and c.channel_id = v_channel_id for update;
  if v_msg.id is null then
    raise exception using message = 'not_found', detail = 'Message not found';
  end if;
  if v_msg.sender_id = v_channel_id and v_me.id <> v_channel_id then
    raise exception using message = 'forbidden', detail = 'Moderators cannot delete the broadcaster''s messages';
  end if;
  update public.pulse_chat c set deleted = true where c.id = v_msg.id;
  return public.pulse_ok('{}'::jsonb, jsonb_build_object('broadcast',
    public.pulse_fx_room_event(v_channel_id, 'chat_delete', jsonb_build_object('messageId', v_msg.id::text))));
end;
$$;

-- Shared checks for timeout / ban: target exists, is not the caller, not the broadcaster, and only
-- the broadcaster can act on a moderator.
create or replace function public.pulse_mod_target(p_channel uuid, p_me uuid, p_target uuid) returns public.pulse_accounts
language plpgsql stable security invoker set search_path = public as $$
declare
  v_target public.pulse_accounts;
begin
  select a.* into v_target from public.pulse_accounts a where a.id = p_target;
  if v_target.id is null then
    raise exception using message = 'not_found', detail = 'Account not found';
  end if;
  if v_target.id = p_me then
    raise exception using message = 'self', detail = 'You cannot do that to yourself';
  end if;
  if v_target.id = p_channel then
    raise exception using message = 'forbidden', detail = 'You cannot do that to the broadcaster';
  end if;
  if p_me <> p_channel and public.pulse_is_mod(p_channel, v_target.id) then
    raise exception using message = 'forbidden', detail = 'Only the broadcaster can do that to a moderator';
  end if;
  return v_target;
end;
$$;

-- Hides a user's recent chat (last 24 h) and returns the chat_purge broadcast.
create or replace function public.pulse_purge_chat(p_channel uuid, p_account uuid) returns jsonb
language plpgsql security invoker set search_path = public as $$
begin
  update public.pulse_chat c set deleted = true
   where c.channel_id = p_channel and c.sender_id = p_account and c.kind = 'chat' and not c.deleted
     and c.created_at > now() - interval '24 hours';
  return public.pulse_fx_room_event(p_channel, 'chat_purge', jsonb_build_object('accountId', p_account));
end;
$$;

-- chat.timeout [M] { channelId, accountId, seconds, reason? } → { until }
create or replace function public.pulse_act_chat_timeout(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_p jsonb := public.pulse_params(p_params);
  v_channel_id uuid := public.pulse_p_uuid(v_p, 'channelId');
  v_target_id uuid := public.pulse_p_uuid(v_p, 'accountId');
  v_seconds integer := public.pulse_p_int(v_p, 'seconds', 1, 1209600);
  v_reason text := public.pulse_p_text(v_p, 'reason', 200, false);
  v_me public.pulse_accounts;
  v_target public.pulse_accounts;
  v_ban public.pulse_bans;
begin
  perform public.pulse_server_row(p_server);
  v_me := public.pulse_me(p_server, p_actor);
  perform public.pulse_channel(v_channel_id);
  perform public.pulse_require_mod(v_channel_id, v_me.id);
  v_target := public.pulse_mod_target(v_channel_id, v_me.id, v_target_id);
  insert into public.pulse_bans as b (channel_id, account_id, until, reason, by_id)
  values (v_channel_id, v_target.id, now() + make_interval(secs => v_seconds), v_reason, v_me.id)
  on conflict (channel_id, account_id) do update
    set until = excluded.until, reason = excluded.reason, by_id = excluded.by_id, created_at = now()
    where b.until is not null;
  select b.* into v_ban from public.pulse_bans b where b.channel_id = v_channel_id and b.account_id = v_target.id;
  return public.pulse_ok(jsonb_build_object('until', public.pulse_iso(v_ban.until)),
                         jsonb_build_object('broadcast', public.pulse_purge_chat(v_channel_id, v_target.id)));
end;
$$;

-- chat.ban [M] { channelId, accountId, reason? } → {}
create or replace function public.pulse_act_chat_ban(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_p jsonb := public.pulse_params(p_params);
  v_channel_id uuid := public.pulse_p_uuid(v_p, 'channelId');
  v_target_id uuid := public.pulse_p_uuid(v_p, 'accountId');
  v_reason text := public.pulse_p_text(v_p, 'reason', 200, false);
  v_me public.pulse_accounts;
  v_target public.pulse_accounts;
begin
  perform public.pulse_server_row(p_server);
  v_me := public.pulse_me(p_server, p_actor);
  perform public.pulse_channel(v_channel_id);
  perform public.pulse_require_mod(v_channel_id, v_me.id);
  v_target := public.pulse_mod_target(v_channel_id, v_me.id, v_target_id);
  insert into public.pulse_bans (channel_id, account_id, until, reason, by_id)
  values (v_channel_id, v_target.id, null, v_reason, v_me.id)
  on conflict (channel_id, account_id) do update
    set until = null, reason = excluded.reason, by_id = excluded.by_id, created_at = now();
  delete from public.pulse_mods m where m.channel_id = v_channel_id and m.account_id = v_target.id;
  return public.pulse_ok('{}'::jsonb, jsonb_build_object('broadcast', public.pulse_purge_chat(v_channel_id, v_target.id)));
end;
$$;

-- chat.unban [M] { channelId, accountId } → {} (also lifts timeouts)
create or replace function public.pulse_act_chat_unban(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_p jsonb := public.pulse_params(p_params);
  v_channel_id uuid := public.pulse_p_uuid(v_p, 'channelId');
  v_target_id uuid := public.pulse_p_uuid(v_p, 'accountId');
  v_me public.pulse_accounts;
begin
  perform public.pulse_server_row(p_server);
  v_me := public.pulse_me(p_server, p_actor);
  perform public.pulse_channel(v_channel_id);
  perform public.pulse_require_mod(v_channel_id, v_me.id);
  delete from public.pulse_bans b where b.channel_id = v_channel_id and b.account_id = v_target_id;
  return public.pulse_ok('{}'::jsonb);
end;
$$;

-- chat.clear [M] { channelId } → {} (broadcast chat_clear)
create or replace function public.pulse_act_chat_clear(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_p jsonb := public.pulse_params(p_params);
  v_channel_id uuid := public.pulse_p_uuid(v_p, 'channelId');
  v_me public.pulse_accounts;
begin
  perform public.pulse_server_row(p_server);
  v_me := public.pulse_me(p_server, p_actor);
  perform public.pulse_channel(v_channel_id);
  perform public.pulse_require_mod(v_channel_id, v_me.id);
  update public.pulse_chat c set deleted = true where c.channel_id = v_channel_id and not c.deleted;
  return public.pulse_ok('{}'::jsonb, jsonb_build_object('broadcast',
    public.pulse_fx_room_event(v_channel_id, 'chat_clear', '{}'::jsonb)));
end;
$$;

-- chat.settings [O] ChatSettings (partial) → { chatSettings } (broadcast settings)
create or replace function public.pulse_act_chat_settings(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_p jsonb := public.pulse_params(p_params);
  v_me public.pulse_accounts;
  v_cs jsonb;
  v_words text[] := '{}';
  v_item jsonb;
  v_word text;
begin
  perform public.pulse_server_row(p_server);
  v_me := public.pulse_me(p_server, p_actor, true);
  if not (v_p ?| array['slowMode', 'followersOnly', 'subsOnly', 'emoteOnly', 'linksAllowed', 'bannedWords']) then
    perform public.pulse_bad('params must include at least one chat setting');
  end if;
  v_cs := public.pulse_default_chat_settings() || v_me.chat_settings;
  if v_p ? 'slowMode' and v_p -> 'slowMode' <> 'null' then
    v_cs := v_cs || jsonb_build_object('slowMode', public.pulse_p_int(v_p, 'slowMode', 0, 3600));
  end if;
  if v_p ? 'followersOnly' and v_p -> 'followersOnly' <> 'null' then
    v_cs := v_cs || jsonb_build_object('followersOnly', public.pulse_p_int(v_p, 'followersOnly', -1, 129600));
  end if;
  if v_p ? 'subsOnly' and v_p -> 'subsOnly' <> 'null' then
    v_cs := v_cs || jsonb_build_object('subsOnly', public.pulse_p_bool(v_p, 'subsOnly', true));
  end if;
  if v_p ? 'emoteOnly' and v_p -> 'emoteOnly' <> 'null' then
    v_cs := v_cs || jsonb_build_object('emoteOnly', public.pulse_p_bool(v_p, 'emoteOnly', true));
  end if;
  if v_p ? 'linksAllowed' and v_p -> 'linksAllowed' <> 'null' then
    v_cs := v_cs || jsonb_build_object('linksAllowed', public.pulse_p_bool(v_p, 'linksAllowed', true));
  end if;
  if v_p ? 'bannedWords' and v_p -> 'bannedWords' <> 'null' then
    if jsonb_typeof(v_p -> 'bannedWords') <> 'array' then
      perform public.pulse_bad('params.bannedWords must be an array');
    end if;
    if jsonb_array_length(v_p -> 'bannedWords') > 200 then
      perform public.pulse_bad('params.bannedWords must have at most 200 items');
    end if;
    for v_item in select e from jsonb_array_elements(v_p -> 'bannedWords') as t(e) loop
      if jsonb_typeof(v_item) <> 'string' then
        perform public.pulse_bad('params.bannedWords items must be strings');
      end if;
      v_word := lower(public.pulse_clean_text(v_item #>> '{}'));
      if v_word = '' or char_length(v_word) > 40 then
        perform public.pulse_bad('params.bannedWords items must be 1-40 characters');
      end if;
      if not (v_word = any (v_words)) then
        v_words := v_words || v_word;
      end if;
    end loop;
    v_cs := v_cs || jsonb_build_object('bannedWords', to_jsonb(v_words));
  end if;
  update public.pulse_accounts a set chat_settings = v_cs where a.id = v_me.id;
  return public.pulse_ok(jsonb_build_object('chatSettings', v_cs), jsonb_build_object('broadcast',
    public.pulse_fx_room_event(v_me.id, 'settings', jsonb_build_object('chatSettings', v_cs))));
end;
$$;

create or replace function public.pulse_mods_of(p_channel uuid) returns jsonb
language sql stable security invoker set search_path = public as $$
  select coalesce(jsonb_agg(public.pulse_dto_card(a) order by m.created_at, a.handle), '[]'::jsonb)
  from public.pulse_mods m join public.pulse_accounts a on a.id = m.account_id
  where m.channel_id = p_channel
$$;

-- mods.list [O] {} → { mods: ChannelCard[] }
create or replace function public.pulse_act_mods_list(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_me public.pulse_accounts;
begin
  perform public.pulse_server_row(p_server);
  v_me := public.pulse_me(p_server, p_actor);
  return public.pulse_ok(jsonb_build_object('mods', public.pulse_mods_of(v_me.id)));
end;
$$;

-- mods.set [O] { handle, mod } → { mods }
create or replace function public.pulse_act_mods_set(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_p jsonb := public.pulse_params(p_params);
  v_handle text := public.pulse_p_handle(v_p, 'handle');
  v_mod boolean := public.pulse_p_bool(v_p, 'mod', true);
  v_me public.pulse_accounts;
  v_target public.pulse_accounts;
begin
  perform public.pulse_server_row(p_server);
  v_me := public.pulse_me(p_server, p_actor);
  v_target := public.pulse_account_by_handle(v_handle);
  if v_target.id is null then
    raise exception using message = 'not_found', detail = 'No channel with that handle';
  end if;
  if v_target.id = v_me.id then
    raise exception using message = 'self', detail = 'You are already the broadcaster';
  end if;
  if v_mod then
    insert into public.pulse_mods (channel_id, account_id) values (v_me.id, v_target.id) on conflict do nothing;
    delete from public.pulse_bans b where b.channel_id = v_me.id and b.account_id = v_target.id;
  else
    delete from public.pulse_mods m where m.channel_id = v_me.id and m.account_id = v_target.id;
  end if;
  return public.pulse_ok(jsonb_build_object('mods', public.pulse_mods_of(v_me.id)));
end;
$$;

-- bans.list [M] { channelId? } → { bans: [{ account, until, reason, by, at }] } (active bans and timeouts)
create or replace function public.pulse_act_bans_list(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_p jsonb := public.pulse_params(p_params);
  v_me public.pulse_accounts;
  v_channel_id uuid;
  v_bans jsonb;
begin
  perform public.pulse_server_row(p_server);
  v_me := public.pulse_me(p_server, p_actor);
  v_channel_id := coalesce(public.pulse_p_uuid(v_p, 'channelId', false), v_me.id);
  perform public.pulse_channel(v_channel_id);
  perform public.pulse_require_mod(v_channel_id, v_me.id);
  select coalesce(jsonb_agg(jsonb_build_object(
           'account', public.pulse_dto_card(a), 'until', public.pulse_iso(b.until), 'reason', b.reason,
           'by', public.pulse_dto_mini(b.by_id), 'at', public.pulse_iso(b.created_at))
         order by b.created_at desc), '[]'::jsonb) into v_bans
  from public.pulse_bans b join public.pulse_accounts a on a.id = b.account_id
  where b.channel_id = v_channel_id and (b.until is null or b.until > now());
  return public.pulse_ok(jsonb_build_object('bans', v_bans));
end;
$$;

-- user.card [A] { channelId, accountId } → { account, followingSince, sub, isMod, isBanned, bannedUntil, messages }
create or replace function public.pulse_act_user_card(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb
language plpgsql security invoker set search_path = public as $$
declare
  v_p jsonb := public.pulse_params(p_params);
  v_channel_id uuid := public.pulse_p_uuid(v_p, 'channelId');
  v_target_id uuid := public.pulse_p_uuid(v_p, 'accountId');
  v_me public.pulse_accounts;
  v_target public.pulse_accounts;
  v_ban public.pulse_bans;
  v_messages jsonb := '[]'::jsonb;
begin
  perform public.pulse_server_row(p_server);
  v_me := public.pulse_account_of(p_server, p_actor);
  perform public.pulse_channel(v_channel_id);
  select a.* into v_target from public.pulse_accounts a where a.id = v_target_id;
  if v_target.id is null then
    raise exception using message = 'not_found', detail = 'Account not found';
  end if;
  v_ban := public.pulse_active_ban(v_channel_id, v_target.id);
  if v_me.id is not null and (v_me.id = v_channel_id or public.pulse_is_mod(v_channel_id, v_me.id)) then
    select coalesce(jsonb_agg(public.pulse_dto_chat(c) order by c.id), '[]'::jsonb) into v_messages
    from (select x.* from public.pulse_chat x
          where x.channel_id = v_channel_id and x.sender_id = v_target.id and x.kind = 'chat' and not x.deleted
          order by x.id desc limit 20) c;
  end if;
  return public.pulse_ok(jsonb_build_object(
    'account', public.pulse_dto_card(v_target),
    'followingSince', (select public.pulse_iso(f.created_at) from public.pulse_follows f
                       where f.follower_id = v_target.id and f.channel_id = v_channel_id),
    'sub', public.pulse_dto_sub(public.pulse_active_sub(v_target.id, v_channel_id)),
    'isMod', public.pulse_is_mod(v_channel_id, v_target.id),
    'isBanned', v_ban.channel_id is not null,
    'bannedUntil', public.pulse_iso(v_ban.until),
    'messages', v_messages));
end;
$$;
