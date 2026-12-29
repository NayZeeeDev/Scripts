-- Runs automatically on start. Import by hand only if your database user cannot create tables.

CREATE TABLE IF NOT EXISTS `bossmenu_jobs` (
    `name` VARCHAR(40) NOT NULL,
    `label` VARCHAR(60) NOT NULL,
    `job_type` VARCHAR(30) NOT NULL DEFAULT '',
    `society` VARCHAR(60) NOT NULL,
    `accent` VARCHAR(7) NOT NULL DEFAULT '',
    `logo` VARCHAR(300) NOT NULL DEFAULT '',
    `logo_locked` TINYINT(1) NOT NULL DEFAULT 0,
    `default_stash` INT NOT NULL DEFAULT 0,
    `delivery_minutes` INT NOT NULL DEFAULT 120,
    `society_payroll` TINYINT(1) NOT NULL DEFAULT 1,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`name`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Jobs deleted in game that still exist in the framework's own files, so they are not imported again.
CREATE TABLE IF NOT EXISTS `bossmenu_removed_jobs` (
    `name` VARCHAR(40) NOT NULL,
    PRIMARY KEY (`name`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `bossmenu_grades` (
    `job` VARCHAR(40) NOT NULL,
    `grade` INT NOT NULL,
    `grade_key` VARCHAR(50) NOT NULL,
    `label` VARCHAR(50) NOT NULL,
    `salary` INT UNSIGNED NOT NULL DEFAULT 0,
    `boss_access` TINYINT(1) NOT NULL DEFAULT 0,
    `permissions` LONGTEXT NOT NULL,
    PRIMARY KEY (`job`, `grade`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `bossmenu_employees` (
    `job` VARCHAR(40) NOT NULL,
    `citizenid` VARCHAR(80) NOT NULL,
    `name` VARCHAR(100) NOT NULL DEFAULT '',
    `salary` INT NOT NULL DEFAULT -1,
    `permissions` LONGTEXT NULL,
    `accrued_seconds` INT UNSIGNED NOT NULL DEFAULT 0,
    `hired_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `last_seen` TIMESTAMP NULL DEFAULT NULL,
    PRIMARY KEY (`job`, `citizenid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `bossmenu_accounts` (
    `society` VARCHAR(60) NOT NULL,
    `balance` BIGINT UNSIGNED NOT NULL DEFAULT 0,
    PRIMARY KEY (`society`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `bossmenu_ledger` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `job` VARCHAR(40) NOT NULL,
    `type` VARCHAR(20) NOT NULL,
    `amount` BIGINT NOT NULL,
    `actor_id` VARCHAR(80) NOT NULL DEFAULT '',
    `actor_name` VARCHAR(100) NOT NULL DEFAULT '',
    `memo` VARCHAR(160) NOT NULL DEFAULT '',
    `reference` VARCHAR(24) NOT NULL DEFAULT '',
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    KEY `job_time` (`job`, `created_at`),
    KEY `reference` (`reference`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `bossmenu_attendance` (
    `job` VARCHAR(40) NOT NULL,
    `citizenid` VARCHAR(80) NOT NULL,
    `day` DATE NOT NULL,
    `seconds` INT UNSIGNED NOT NULL DEFAULT 0,
    PRIMARY KEY (`job`, `citizenid`, `day`),
    KEY `job_day` (`job`, `day`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `bossmenu_shifts` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `job` VARCHAR(40) NOT NULL,
    `citizenid` VARCHAR(80) NOT NULL,
    `clock_in` INT UNSIGNED NOT NULL,
    `clock_out` INT UNSIGNED NOT NULL DEFAULT 0,
    `last_tick` INT UNSIGNED NOT NULL DEFAULT 0,
    `active_seconds` INT UNSIGNED NOT NULL DEFAULT 0,
    `idle_seconds` INT UNSIGNED NOT NULL DEFAULT 0,
    PRIMARY KEY (`id`),
    KEY `person` (`job`, `citizenid`, `clock_in`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `bossmenu_items` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `job` VARCHAR(40) NOT NULL,
    `item` VARCHAR(80) NOT NULL,
    `label` VARCHAR(80) NOT NULL,
    `category` VARCHAR(40) NOT NULL DEFAULT 'general',
    `price` INT UNSIGNED NOT NULL DEFAULT 0,
    `min_grade` INT NOT NULL DEFAULT 0,
    `delivery_minutes` INT NOT NULL DEFAULT -1,
    PRIMARY KEY (`id`),
    UNIQUE KEY `job_item` (`job`, `item`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `bossmenu_orders` (
    `id` VARCHAR(16) NOT NULL,
    `job` VARCHAR(40) NOT NULL,
    `stash` INT UNSIGNED NOT NULL,
    `items` LONGTEXT NOT NULL,
    `pending` LONGTEXT NOT NULL,
    `total` BIGINT UNSIGNED NOT NULL DEFAULT 0,
    `status` VARCHAR(12) NOT NULL DEFAULT 'pending',
    `source` VARCHAR(12) NOT NULL DEFAULT 'manual',
    `template_id` INT UNSIGNED NOT NULL DEFAULT 0,
    `ordered_by` VARCHAR(80) NOT NULL DEFAULT '',
    `ordered_name` VARCHAR(100) NOT NULL DEFAULT '',
    `created_at` INT UNSIGNED NOT NULL,
    `deliver_at` INT UNSIGNED NOT NULL,
    `delivered_at` INT UNSIGNED NOT NULL DEFAULT 0,
    PRIMARY KEY (`id`),
    KEY `due` (`status`, `deliver_at`),
    KEY `job_time` (`job`, `created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `bossmenu_restock` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `job` VARCHAR(40) NOT NULL,
    `name` VARCHAR(50) NOT NULL,
    `stash` INT UNSIGNED NOT NULL,
    `items` LONGTEXT NOT NULL,
    `mode` VARCHAR(10) NOT NULL DEFAULT 'manual',
    `every_hours` INT UNSIGNED NOT NULL DEFAULT 0,
    `next_run` INT UNSIGNED NOT NULL DEFAULT 0,
    `created_by` VARCHAR(100) NOT NULL DEFAULT '',
    PRIMARY KEY (`id`),
    KEY `job` (`job`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `bossmenu_outfits` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `job` VARCHAR(40) NOT NULL,
    `name` VARCHAR(50) NOT NULL,
    `gender` VARCHAR(8) NOT NULL,
    `data` LONGTEXT NOT NULL,
    `created_by` VARCHAR(100) NOT NULL DEFAULT '',
    PRIMARY KEY (`id`),
    KEY `job` (`job`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `bossmenu_outfit_grades` (
    `outfit_id` INT UNSIGNED NOT NULL,
    `job` VARCHAR(40) NOT NULL,
    `grade` INT NOT NULL,
    PRIMARY KEY (`outfit_id`, `grade`),
    KEY `job` (`job`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `bossmenu_points` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `job` VARCHAR(40) NOT NULL,
    `kind` VARCHAR(10) NOT NULL,
    `mode` VARCHAR(10) NOT NULL,
    `label` VARCHAR(50) NOT NULL,
    `x` DOUBLE NOT NULL,
    `y` DOUBLE NOT NULL,
    `z` DOUBLE NOT NULL,
    `heading` DOUBLE NOT NULL DEFAULT 0,
    `radius` DOUBLE NOT NULL DEFAULT 1.2,
    `model` VARCHAR(60) NOT NULL DEFAULT '',
    `scenario` VARCHAR(60) NOT NULL DEFAULT '',
    `min_grade` INT NOT NULL DEFAULT 0,
    `slots` INT UNSIGNED NOT NULL DEFAULT 50,
    `weight` INT UNSIGNED NOT NULL DEFAULT 100000,
    PRIMARY KEY (`id`),
    KEY `job` (`job`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `bossmenu_audit` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `job` VARCHAR(40) NOT NULL,
    `action` VARCHAR(40) NOT NULL,
    `severity` VARCHAR(8) NOT NULL DEFAULT 'info',
    `actor_id` VARCHAR(80) NOT NULL DEFAULT '',
    `actor_name` VARCHAR(100) NOT NULL DEFAULT '',
    `target_id` VARCHAR(80) NOT NULL DEFAULT '',
    `target_name` VARCHAR(100) NOT NULL DEFAULT '',
    `details` VARCHAR(255) NOT NULL DEFAULT '',
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    KEY `job_time` (`job`, `id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `bossmenu_inbox` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `job` VARCHAR(40) NOT NULL,
    `kind` VARCHAR(16) NOT NULL,
    `severity` VARCHAR(8) NOT NULL DEFAULT 'info',
    `title` VARCHAR(80) NOT NULL,
    `message` VARCHAR(255) NOT NULL,
    `created_at` INT UNSIGNED NOT NULL,
    PRIMARY KEY (`id`),
    KEY `job_time` (`job`, `id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `bossmenu_inbox_reads` (
    `job` VARCHAR(40) NOT NULL,
    `citizenid` VARCHAR(80) NOT NULL,
    `last_read` INT UNSIGNED NOT NULL DEFAULT 0,
    PRIMARY KEY (`job`, `citizenid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `bossmenu_queue` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `citizenid` VARCHAR(80) NOT NULL,
    `job` VARCHAR(40) NOT NULL,
    `action` VARCHAR(16) NOT NULL,
    `payload` LONGTEXT NOT NULL,
    `expires_at` INT UNSIGNED NOT NULL DEFAULT 0,
    PRIMARY KEY (`id`),
    KEY `citizenid` (`citizenid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Audit rows cannot be edited or removed, not even by this resource.
CREATE TRIGGER IF NOT EXISTS `bossmenu_audit_no_update` BEFORE UPDATE ON `bossmenu_audit`
    FOR EACH ROW SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'bossmenu_audit is append-only';

CREATE TRIGGER IF NOT EXISTS `bossmenu_audit_no_delete` BEFORE DELETE ON `bossmenu_audit`
    FOR EACH ROW SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'bossmenu_audit is append-only';
