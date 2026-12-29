-- nayzeee-salon. Runs automatically on first start (Config.AutoInstallSQL); you can
-- also import it by hand. Safe to run more than once. `salon` is always the key
-- of an entry in config/salons.lua.

CREATE TABLE IF NOT EXISTS `nzsalon_salons` (
    `id` VARCHAR(40) NOT NULL,
    `owner` VARCHAR(80) DEFAULT NULL,
    `owner_name` VARCHAR(80) DEFAULT NULL,
    `rating_sum` DOUBLE NOT NULL DEFAULT 0,
    `rating_count` INT UNSIGNED NOT NULL DEFAULT 0,
    `layout` LONGTEXT DEFAULT NULL,
    PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- uses and present describe the bottle on the shelf, rack the spares in the stock room
CREATE TABLE IF NOT EXISTS `nzsalon_stock` (
    `salon` VARCHAR(40) NOT NULL,
    `product` VARCHAR(40) NOT NULL,
    `uses` TINYINT UNSIGNED NOT NULL DEFAULT 5,
    `present` TINYINT(1) NOT NULL DEFAULT 1,
    `rack` INT UNSIGNED NOT NULL DEFAULT 0,
    PRIMARY KEY (`salon`, `product`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `nzsalon_staff` (
    `salon` VARCHAR(40) NOT NULL,
    `identifier` VARCHAR(80) NOT NULL,
    `name` VARCHAR(80) NOT NULL,
    `percent` TINYINT UNSIGNED NOT NULL DEFAULT 50,
    `colouring` INT UNSIGNED NOT NULL DEFAULT 0,
    `cutting` INT UNSIGNED NOT NULL DEFAULT 0,
    `styling` INT UNSIGNED NOT NULL DEFAULT 0,
    `manicure` INT UNSIGNED NOT NULL DEFAULT 0,
    `served` INT UNSIGNED NOT NULL DEFAULT 0,
    `portrait` MEDIUMTEXT DEFAULT NULL,
    `hired_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`salon`, `identifier`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `nzsalon_applications` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `salon` VARCHAR(40) NOT NULL,
    `identifier` VARCHAR(80) NOT NULL,
    `name` VARCHAR(80) NOT NULL,
    `percent` TINYINT UNSIGNED NOT NULL,
    `note` VARCHAR(500) NOT NULL DEFAULT '',
    `portrait` MEDIUMTEXT DEFAULT NULL,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    UNIQUE KEY `one_each` (`salon`, `identifier`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Appointments of real players. `held` is what they paid up front; anything
-- still waiting or in service when the server stops is refunded on the next start.
CREATE TABLE IF NOT EXISTS `nzsalon_bookings` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `salon` VARCHAR(40) NOT NULL,
    `customer` VARCHAR(80) NOT NULL,
    `customer_name` VARCHAR(80) NOT NULL,
    `stylist` VARCHAR(80) DEFAULT NULL,
    `service` VARCHAR(10) NOT NULL,
    `request` VARCHAR(255) NOT NULL,
    `held` INT UNSIGNED NOT NULL,
    `paid` INT UNSIGNED DEFAULT NULL,
    `score` TINYINT UNSIGNED DEFAULT NULL,
    `status` VARCHAR(10) NOT NULL DEFAULT 'waiting',
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    KEY `open` (`status`),
    KEY `customer` (`customer`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Every dollar the salons pay anyone. Rows with paid = 0 belong to someone who
-- was offline, and go into their bank the next time they log in.
CREATE TABLE IF NOT EXISTS `nzsalon_ledger` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `salon` VARCHAR(40) NOT NULL,
    `identifier` VARCHAR(80) NOT NULL,
    `kind` VARCHAR(12) NOT NULL,
    `service` VARCHAR(10) DEFAULT NULL,
    `amount` INT UNSIGNED NOT NULL,
    `paid` TINYINT(1) NOT NULL DEFAULT 0,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    KEY `owed` (`identifier`, `paid`),
    KEY `by_day` (`salon`, `created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- The hair and nails each character is wearing
CREATE TABLE IF NOT EXISTS `nzsalon_looks` (
    `identifier` VARCHAR(80) NOT NULL,
    `hair` TEXT DEFAULT NULL,
    `nails` TEXT DEFAULT NULL,
    PRIMARY KEY (`identifier`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Nails players designed themselves: one picture of all ten. Only what someone is
-- wearing is kept. `links` lists any web pictures used in it.
CREATE TABLE IF NOT EXISTS `nzsalon_designs` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `identifier` VARCHAR(80) NOT NULL,
    `image` MEDIUMTEXT NOT NULL,
    `links` TEXT DEFAULT NULL,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    KEY `wearer` (`identifier`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Deliveries that have been paid for but not unpacked yet
CREATE TABLE IF NOT EXISTS `nzsalon_orders` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `salon` VARCHAR(40) NOT NULL,
    `items` TEXT NOT NULL,
    `count` INT UNSIGNED NOT NULL,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Bank balances. Only used when no framework is running.
CREATE TABLE IF NOT EXISTS `nzsalon_wallet` (
    `identifier` VARCHAR(80) NOT NULL,
    `bank` INT NOT NULL DEFAULT 5000,
    PRIMARY KEY (`identifier`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
