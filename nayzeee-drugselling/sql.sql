-- nayzeee-drugselling 1.0 - the resource creates and upgrades every table on start.
-- Run this only if your database user can't CREATE / ALTER tables.

CREATE TABLE IF NOT EXISTS `drug_selling_skills` (
    `id` INT NOT NULL AUTO_INCREMENT,
    `levelpoints` VARCHAR(50) DEFAULT NULL,
    `name` VARCHAR(50) DEFAULT NULL,
    `user` VARCHAR(50) DEFAULT NULL,
    PRIMARY KEY (`id`)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS `cs_stash_bags` (
    `id` VARCHAR(16) NOT NULL,
    `contents` LONGTEXT NOT NULL,
    `skims` LONGTEXT NULL,
    `quality` LONGTEXT NULL,
    `full` TINYINT NOT NULL DEFAULT 0,
    `location` VARCHAR(64) NOT NULL DEFAULT 'inv',
    `owner` VARCHAR(64) NULL,
    `coords` VARCHAR(96) NULL,
    `created` INT NOT NULL DEFAULT 0,
    PRIMARY KEY (`id`),
    INDEX (`location`)
) ENGINE=InnoDB;

-- heat, active SIM and saved street offer per character
CREATE TABLE IF NOT EXISTS `cs_drug_players` (
    `identifier` VARCHAR(64) NOT NULL,
    `heat` FLOAT NOT NULL DEFAULT 0,
    `heat_at` INT NOT NULL DEFAULT 0,
    `sim` VARCHAR(16) NULL,
    `preset` VARCHAR(255) NULL,
    `bag_xp` INT NOT NULL DEFAULT 0,
    PRIMARY KEY (`identifier`)
) ENGINE=InnoDB;

-- burner SIMs (burned = 1 after Burn SIM; police can still read unburned seized phones)
CREATE TABLE IF NOT EXISTS `cs_sims` (
    `sim` VARCHAR(16) NOT NULL,
    `owner` VARCHAR(64) NOT NULL,
    `created` INT NOT NULL DEFAULT 0,
    `burned` TINYINT NOT NULL DEFAULT 0,
    PRIMARY KEY (`sim`),
    INDEX (`owner`)
) ENGINE=InnoDB;

-- every payout (dealer sale, drop box, driver, order bonus, laundering, street)
CREATE TABLE IF NOT EXISTS `cs_ledger` (
    `id` INT NOT NULL AUTO_INCREMENT,
    `identifier` VARCHAR(64) NOT NULL,
    `kind` VARCHAR(16) NOT NULL,
    `fence` VARCHAR(32) NULL,
    `amount` INT NOT NULL DEFAULT 0,
    `detail` VARCHAR(255) NULL,
    `time` INT NOT NULL,
    PRIMARY KEY (`id`),
    INDEX (`identifier`),
    INDEX (`time`)
) ENGINE=InnoDB;

-- dealer orders (Jobs tab)
CREATE TABLE IF NOT EXISTS `cs_requests` (
    `id` INT NOT NULL AUTO_INCREMENT,
    `identifier` VARCHAR(64) NOT NULL,
    `fence` VARCHAR(32) NOT NULL,
    `item` VARCHAR(64) NOT NULL,
    `qty` INT NOT NULL,
    `done` INT NOT NULL DEFAULT 0,
    `mult` FLOAT NOT NULL,
    `expires` INT NOT NULL,
    `status` VARCHAR(12) NOT NULL DEFAULT 'open',
    PRIMARY KEY (`id`),
    INDEX (`identifier`)
) ENGINE=InnoDB;

-- Boss Panel live settings (delete a row = back to config.lua)
CREATE TABLE IF NOT EXISTS `cs_overrides` (
    `path` VARCHAR(128) NOT NULL,
    `value` TEXT NOT NULL,
    `by` VARCHAR(64) NULL,
    `time` INT NOT NULL DEFAULT 0,
    PRIMARY KEY (`path`)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS `cs_fence_rep` (
    `identifier` VARCHAR(64) NOT NULL,
    `fence` VARCHAR(32) NOT NULL,
    `deals` INT NOT NULL DEFAULT 0,
    `points` INT NOT NULL DEFAULT 0,
    PRIMARY KEY (`identifier`, `fence`)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS `cs_fence_texts` (
    `id` INT NOT NULL AUTO_INCREMENT,
    `identifier` VARCHAR(64) NOT NULL,
    `sim` VARCHAR(16) NULL,
    `contact` VARCHAR(32) NOT NULL,
    `from_me` TINYINT NOT NULL DEFAULT 0,
    `body` VARCHAR(500) NOT NULL,
    `time` INT NOT NULL,
    `seen` TINYINT NOT NULL DEFAULT 0,
    PRIMARY KEY (`id`),
    INDEX (`identifier`, `contact`),
    INDEX (`sim`, `contact`)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS `cs_fence_payouts` (
    `id` INT NOT NULL AUTO_INCREMENT,
    `identifier` VARCHAR(64) NOT NULL,
    `fence` VARCHAR(32) NOT NULL,
    `amount` INT NOT NULL,
    `account` VARCHAR(24) NOT NULL,
    `due` INT NOT NULL,
    `method` VARCHAR(12) NOT NULL DEFAULT 'wire',
    `kind` VARCHAR(16) NOT NULL DEFAULT 'sale',
    `status` VARCHAR(12) NOT NULL DEFAULT 'pending',
    `note` VARCHAR(255) NULL,
    PRIMARY KEY (`id`),
    INDEX (`identifier`)
) ENGINE=InnoDB;

-- hood zones + turf (seeded from Config.Zones on first start)
CREATE TABLE IF NOT EXISTS `cs_drug_zones` (
    `id` VARCHAR(32) NOT NULL,
    `label` VARCHAR(64) NOT NULL,
    `x` FLOAT NOT NULL, `y` FLOAT NOT NULL, `z` FLOAT NOT NULL,
    `radius` FLOAT NOT NULL DEFAULT 40,
    `hotspot` TINYINT NOT NULL DEFAULT 0,
    `owner` VARCHAR(64) NULL,
    `cut` FLOAT NULL,
    `balance` INT NOT NULL DEFAULT 0,
    `points` LONGTEXT NULL,
    PRIMARY KEY (`id`)
) ENGINE=InnoDB;

-- credit: product a dealer fronted
CREATE TABLE IF NOT EXISTS `cs_drug_fronts` (
    `id` INT NOT NULL AUTO_INCREMENT,
    `identifier` VARCHAR(64) NOT NULL,
    `fence` VARCHAR(32) NOT NULL,
    `item` VARCHAR(64) NOT NULL,
    `qty` INT NOT NULL,
    `owed` INT NOT NULL,
    `paid` INT NOT NULL DEFAULT 0,
    `created` INT NOT NULL,
    `due` INT NOT NULL,
    `status` VARCHAR(12) NOT NULL DEFAULT 'open',
    `hit_at` INT NOT NULL DEFAULT 0,
    PRIMARY KEY (`id`),
    INDEX (`identifier`)
) ENGINE=InnoDB;

-- Boss Panel change log
CREATE TABLE IF NOT EXISTS `cs_drug_log` (
    `id` INT NOT NULL AUTO_INCREMENT,
    `by` VARCHAR(64) NULL,
    `action` VARCHAR(255) NOT NULL,
    `time` INT NOT NULL,
    PRIMARY KEY (`id`),
    INDEX (`time`)
) ENGINE=InnoDB;

-- players blocked from the drug economy (Boss Panel > Players)
CREATE TABLE IF NOT EXISTS `cs_drug_bans` (
    `identifier` VARCHAR(64) NOT NULL,
    `name` VARCHAR(64) NULL,
    `reason` VARCHAR(160) NULL,
    `by` VARCHAR(64) NULL,
    `time` INT NOT NULL DEFAULT 0,
    PRIMARY KEY (`identifier`)
) ENGINE=InnoDB;

-- what is saved on a burner SIM: names, blocked numbers, notes, settings, call log
CREATE TABLE IF NOT EXISTS `cs_phone_data` (
    `sim` VARCHAR(16) NOT NULL,
    `data` LONGTEXT NOT NULL,
    PRIMARY KEY (`sim`)
) ENGINE=InnoDB;
