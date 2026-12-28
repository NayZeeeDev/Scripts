-- nayzeee-cryptomining. GENERATED from server/schema.lua by tests/gen_install.lua.
-- The script creates these tables by itself on the first start. This file is only for servers whose
-- database user may not create tables.

CREATE TABLE IF NOT EXISTS `nayzeee_cryptomining_facilities` (  `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
  `label` VARCHAR(60) NOT NULL,
  `shell` VARCHAR(30) NOT NULL,
  `price` INT UNSIGNED NOT NULL DEFAULT 0,
  `tier` TINYINT UNSIGNED NOT NULL DEFAULT 1,
  `max_tier` TINYINT UNSIGNED NOT NULL DEFAULT 5,
  `entrance` VARCHAR(160) NOT NULL,
  `job` VARCHAR(50) DEFAULT NULL,
  `gang` VARCHAR(50) DEFAULT NULL,
  `owner` VARCHAR(80) DEFAULT NULL,
  `owner_name` VARCHAR(80) DEFAULT NULL,
  `levels` VARCHAR(255) NOT NULL,
  `pool` VARCHAR(30) NOT NULL DEFAULT 'harbor',
  `autopay` TINYINT(1) NOT NULL DEFAULT 0,
  `bill` DECIMAL(12,2) NOT NULL DEFAULT 0,
  `kwh` DECIMAL(14,3) NOT NULL DEFAULT 0,
  `bill_next` INT UNSIGNED NOT NULL DEFAULT 0,
  `disconnected` TINYINT(1) NOT NULL DEFAULT 0,
  `tripped` TINYINT(1) NOT NULL DEFAULT 0,
  `temp` DECIMAL(5,2) NOT NULL DEFAULT 21,
  `state` TEXT DEFAULT NULL,
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `owner` (`owner`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `nayzeee_cryptomining_crew` (  `facility_id` INT UNSIGNED NOT NULL,
  `identifier` VARCHAR(80) NOT NULL,
  `name` VARCHAR(80) NOT NULL,
  `perms` VARCHAR(255) NOT NULL,
  `accepted` TINYINT(1) NOT NULL DEFAULT 0,
  PRIMARY KEY (`facility_id`, `identifier`),
  CONSTRAINT `nayzeee_cryptomining_crew_facility` FOREIGN KEY (`facility_id`) REFERENCES `nayzeee_cryptomining_facilities` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `nayzeee_cryptomining_components` (  `serial` VARCHAR(24) NOT NULL,
  `facility_id` INT UNSIGNED DEFAULT NULL,
  `item` VARCHAR(50) NOT NULL,
  `cond` DECIMAL(6,3) NOT NULL DEFAULT 100,
  `state` VARCHAR(12) NOT NULL DEFAULT 'storage',
  `holder` VARCHAR(80) DEFAULT NULL,
  `equip_id` VARCHAR(24) DEFAULT NULL,
  `slot` VARCHAR(12) DEFAULT NULL,
  `data` VARCHAR(500) DEFAULT NULL,
  PRIMARY KEY (`serial`),
  KEY `facility_id` (`facility_id`),
  KEY `holder` (`holder`),
  CONSTRAINT `nayzeee_cryptomining_components_facility` FOREIGN KEY (`facility_id`) REFERENCES `nayzeee_cryptomining_facilities` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `nayzeee_cryptomining_equipment` (  `id` VARCHAR(24) NOT NULL,
  `facility_id` INT UNSIGNED NOT NULL,
  `item` VARCHAR(50) NOT NULL,
  `x` DECIMAL(8,3) NOT NULL,
  `y` DECIMAL(8,3) NOT NULL,
  `z` DECIMAL(8,3) NOT NULL,
  `h` DECIMAL(6,2) NOT NULL,
  `parent` VARCHAR(24) DEFAULT NULL,
  `rig` TEXT DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `facility_id` (`facility_id`),
  CONSTRAINT `nayzeee_cryptomining_equipment_facility` FOREIGN KEY (`facility_id`) REFERENCES `nayzeee_cryptomining_facilities` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `nayzeee_cryptomining_orders` (  `id` VARCHAR(24) NOT NULL,
  `facility_id` INT UNSIGNED NOT NULL,
  `items` TEXT NOT NULL,
  `total` INT UNSIGNED NOT NULL,
  `buyer` VARCHAR(80) NOT NULL,
  `ordered_at` INT UNSIGNED NOT NULL,
  `ready_at` INT UNSIGNED NOT NULL,
  `mode` VARCHAR(10) NOT NULL DEFAULT 'delivery',
  PRIMARY KEY (`id`),
  KEY `facility_id` (`facility_id`),
  CONSTRAINT `nayzeee_cryptomining_orders_facility` FOREIGN KEY (`facility_id`) REFERENCES `nayzeee_cryptomining_facilities` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `nayzeee_cryptomining_wallets` (  `facility_id` INT UNSIGNED NOT NULL,
  `coin` VARCHAR(8) NOT NULL,
  `balance` DECIMAL(20,6) NOT NULL DEFAULT 0,
  PRIMARY KEY (`facility_id`, `coin`),
  CONSTRAINT `nayzeee_cryptomining_wallets_facility` FOREIGN KEY (`facility_id`) REFERENCES `nayzeee_cryptomining_facilities` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `nayzeee_cryptomining_prices` (  `coin` VARCHAR(8) NOT NULL,
  `price` DECIMAL(14,4) NOT NULL,
  `history` TEXT NOT NULL,
  `updated_at` INT UNSIGNED NOT NULL,
  PRIMARY KEY (`coin`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `nayzeee_cryptomining_ledger` (  `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
  `facility_id` INT UNSIGNED NOT NULL,
  `identifier` VARCHAR(80) DEFAULT NULL,
  `kind` VARCHAR(20) NOT NULL,
  `amount` INT NOT NULL,
  `note` VARCHAR(120) DEFAULT NULL,
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `facility_id` (`facility_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `nayzeee_cryptomining_records` (  `kind` VARCHAR(16) NOT NULL,
  `id` VARCHAR(24) NOT NULL,
  `facility_id` INT UNSIGNED NOT NULL,
  `data` TEXT NOT NULL,
  PRIMARY KEY (`kind`, `id`),
  KEY `facility_id` (`facility_id`),
  CONSTRAINT `nayzeee_cryptomining_records_facility` FOREIGN KEY (`facility_id`) REFERENCES `nayzeee_cryptomining_facilities` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `nayzeee_cryptomining_logs` (  `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
  `facility_id` INT UNSIGNED NOT NULL,
  `at` INT UNSIGNED NOT NULL,
  `who` VARCHAR(80) NOT NULL,
  `kind` VARCHAR(16) NOT NULL,
  `text` VARCHAR(160) NOT NULL,
  PRIMARY KEY (`id`),
  KEY `facility_at` (`facility_id`, `at`),
  CONSTRAINT `nayzeee_cryptomining_logs_facility` FOREIGN KEY (`facility_id`) REFERENCES `nayzeee_cryptomining_facilities` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `nayzeee_cryptomining_meta` (  `k` VARCHAR(60) NOT NULL,
  `v` MEDIUMTEXT NOT NULL,
  PRIMARY KEY (`k`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
