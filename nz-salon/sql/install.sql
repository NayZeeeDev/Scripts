-- nz-salon. Runs automatically on first start (Config.AutoInstallSQL); you can
-- also import it by hand. Safe to run more than once.

CREATE TABLE IF NOT EXISTS `nz_salon` (
    `id` TINYINT UNSIGNED NOT NULL DEFAULT 1,
    `owner` VARCHAR(80) DEFAULT NULL,
    `owner_name` VARCHAR(80) DEFAULT NULL,
    `rating_sum` DOUBLE NOT NULL DEFAULT 0,
    `rating_count` INT UNSIGNED NOT NULL DEFAULT 0,
    `layout` LONGTEXT DEFAULT NULL,
    PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `nz_salon_stock` (
    `product` VARCHAR(40) NOT NULL,
    `uses` TINYINT UNSIGNED NOT NULL DEFAULT 5,
    `present` TINYINT(1) NOT NULL DEFAULT 1,
    `rack` INT UNSIGNED NOT NULL DEFAULT 0,
    PRIMARY KEY (`product`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `nz_salon_staff` (
    `identifier` VARCHAR(80) NOT NULL,
    `name` VARCHAR(80) NOT NULL,
    `percent` TINYINT UNSIGNED NOT NULL DEFAULT 50,
    `colouring` INT UNSIGNED NOT NULL DEFAULT 0,
    `cutting` INT UNSIGNED NOT NULL DEFAULT 0,
    `styling` INT UNSIGNED NOT NULL DEFAULT 0,
    `manicure` INT UNSIGNED NOT NULL DEFAULT 0,
    `esthetics` INT UNSIGNED NOT NULL DEFAULT 0,
    `served` INT UNSIGNED NOT NULL DEFAULT 0,
    `portrait` MEDIUMTEXT DEFAULT NULL,
    `hired_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`identifier`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `nz_salon_applications` (
    `identifier` VARCHAR(80) NOT NULL,
    `name` VARCHAR(80) NOT NULL,
    `percent` TINYINT UNSIGNED NOT NULL,
    `note` VARCHAR(400) NOT NULL DEFAULT '',
    `portrait` MEDIUMTEXT DEFAULT NULL,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`identifier`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `nz_salon_looks` (
    `identifier` VARCHAR(80) NOT NULL,
    `hair` TEXT DEFAULT NULL,
    `nails` TEXT DEFAULT NULL,
    PRIMARY KEY (`identifier`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Money owed to someone who was offline. Paid to their bank on next login.
CREATE TABLE IF NOT EXISTS `nz_salon_pending` (
    `identifier` VARCHAR(80) NOT NULL,
    `amount` INT UNSIGNED NOT NULL DEFAULT 0,
    `settled` INT UNSIGNED NOT NULL DEFAULT 0,
    `settled_at` TIMESTAMP NULL DEFAULT NULL,
    PRIMARY KEY (`identifier`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Bank balances. Only used when no framework is running.
CREATE TABLE IF NOT EXISTS `nz_salon_wallet` (
    `identifier` VARCHAR(80) NOT NULL,
    `bank` INT NOT NULL DEFAULT 5000,
    PRIMARY KEY (`identifier`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `nz_salon_orders` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `items` TEXT NOT NULL,
    `count` INT UNSIGNED NOT NULL,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `nz_salon_log` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `stylist` VARCHAR(80) NOT NULL,
    `customer` VARCHAR(80) DEFAULT NULL,
    `kind` VARCHAR(10) NOT NULL,
    `score` TINYINT UNSIGNED NOT NULL,
    `gross` INT UNSIGNED NOT NULL,
    `tip` INT UNSIGNED NOT NULL,
    `stylist_cut` INT UNSIGNED NOT NULL,
    `owner_cut` INT UNSIGNED NOT NULL,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    KEY `stylist` (`stylist`),
    KEY `created` (`created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Visits by real players, for the loyalty stamps.
CREATE TABLE IF NOT EXISTS `nz_salon_loyalty` (
    `identifier` VARCHAR(80) NOT NULL,
    `visits` INT UNSIGNED NOT NULL DEFAULT 0,
    PRIMARY KEY (`identifier`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Before and after photos people chose to add to the lookbook.
CREATE TABLE IF NOT EXISTS `nz_salon_gallery` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `identifier` VARCHAR(80) NOT NULL,
    `customer` VARCHAR(80) NOT NULL,
    `stylist` VARCHAR(80) NOT NULL,
    `kind` VARCHAR(10) NOT NULL,
    `req` TEXT NOT NULL,
    `score` TINYINT UNSIGNED NOT NULL,
    `before_photo` MEDIUMTEXT DEFAULT NULL,
    `after_photo` MEDIUMTEXT NOT NULL,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
