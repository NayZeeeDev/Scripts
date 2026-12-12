-- NAYZEEE TATTOO - optional
-- The resource creates this table by itself on start (server/appearance.lua).
-- Run this file only if your database user is not allowed to CREATE TABLE.
--
-- The tattoos themselves live where illenium-appearance keeps them
-- (playerskins.skin on QB / Qbox, users.skin on ESX). This table is a
-- history: who got what, where, from which artist, and which clothing-pack
-- tattoos a player owns (used to keep addon tattoo slots locked on).

CREATE TABLE IF NOT EXISTS `nayzeee_tattoos` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `owner` VARCHAR(64) NOT NULL,
    `design` VARCHAR(96) NOT NULL,
    `label` VARCHAR(96) NOT NULL,
    `type` VARCHAR(10) NOT NULL,
    `zone` VARCHAR(24) NOT NULL,
    `body_zone` VARCHAR(16) NULL,
    `workflow` VARCHAR(10) NOT NULL,
    `artist` VARCHAR(64) NULL,
    `data` LONGTEXT NULL,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    KEY `owner` (`owner`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
