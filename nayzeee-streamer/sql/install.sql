-- nayzeee-streamer: local tables on the game server's database (oxmysql).
-- The resource runs these same statements on start, so importing this file is optional.
-- Platform data (channels, streams, Sparks) lives in Supabase, not here.

-- Placed studio gear: tripods, ring lights and laptops set down in the world.
-- data holds the gear settings as JSON:
--   tripod    { "camera": "<item>"|null, "pan", "tilt", "fov", "focus" }
--   ringlight { "on", "brightness", "range", "temperature", "color": { "r", "g", "b" }|null }
--   laptop    {}
CREATE TABLE IF NOT EXISTS `nayzeee_streamer_gear` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `owner` VARCHAR(128) NOT NULL,
    `owner_name` VARCHAR(64) NULL DEFAULT NULL,
    `type` VARCHAR(16) NOT NULL,
    `item` VARCHAR(64) NOT NULL,
    `model` VARCHAR(64) NOT NULL,
    `x` DOUBLE NOT NULL,
    `y` DOUBLE NOT NULL,
    `z` DOUBLE NOT NULL,
    `heading` DOUBLE NOT NULL DEFAULT 0,
    `data` LONGTEXT NULL,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    KEY `idx_nayzeee_streamer_gear_owner` (`owner`),
    KEY `idx_nayzeee_streamer_gear_type` (`type`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Earnings cashed out per channel per day on this server (Config.Economy.Cashout.DailyMax).
CREATE TABLE IF NOT EXISTS `nayzeee_streamer_cashouts` (
    `owner` VARCHAR(128) NOT NULL,
    `day` DATE NOT NULL,
    `amount` BIGINT UNSIGNED NOT NULL DEFAULT 0,
    PRIMARY KEY (`owner`, `day`),
    KEY `idx_nayzeee_streamer_cashouts_day` (`day`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
