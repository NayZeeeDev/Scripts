CREATE TABLE IF NOT EXISTS `trading_profiles` (
    `owner` VARCHAR(64) NOT NULL PRIMARY KEY,
    `name` VARCHAR(32) NOT NULL,
    `active_account` INT NULL,
    `settings` LONGTEXT NULL,
    `watchlists` LONGTEXT NULL,
    `workspace` LONGTEXT NULL,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `trading_accounts` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `owner` VARCHAR(64) NOT NULL,
    `kind` VARCHAR(12) NOT NULL,
    `status` VARCHAR(10) NOT NULL DEFAULT 'active',
    `balance` DECIMAL(20,4) NOT NULL DEFAULT 0,
    `start_balance` DECIMAL(20,4) NOT NULL DEFAULT 0,
    `realized` DECIMAL(20,4) NOT NULL DEFAULT 0,
    `fees` DECIMAL(20,4) NOT NULL DEFAULT 0,
    `trades` INT NOT NULL DEFAULT 0,
    `day_start` DECIMAL(20,4) NOT NULL DEFAULT 0,
    `day_key` VARCHAR(10) NULL,
    `peak` DECIMAL(20,4) NOT NULL DEFAULT 0,
    `meta` LONGTEXT NULL,
    `created` INT NOT NULL,
    KEY `owner_kind` (`owner`, `kind`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `trading_positions` (
    `account_id` INT NOT NULL,
    `symbol` VARCHAR(12) NOT NULL,
    `qty` DOUBLE NOT NULL,
    `avg_price` DOUBLE NOT NULL,
    `trade` LONGTEXT NULL,
    PRIMARY KEY (`account_id`, `symbol`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `trading_orders` (
    `id` INT NOT NULL PRIMARY KEY,
    `account_id` INT NOT NULL,
    `symbol` VARCHAR(12) NOT NULL,
    `side` VARCHAR(4) NOT NULL,
    `type` VARCHAR(12) NOT NULL,
    `qty` DOUBLE NOT NULL,
    `filled` DOUBLE NOT NULL DEFAULT 0,
    `avg_fill` DOUBLE NULL,
    `status` VARCHAR(10) NOT NULL,
    `reason` VARCHAR(96) NULL,
    `data` LONGTEXT NULL,
    `created` INT NOT NULL,
    `updated` INT NOT NULL,
    KEY `account_status` (`account_id`, `status`, `id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `trading_fills` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `account_id` INT NOT NULL,
    `order_id` INT NOT NULL,
    `symbol` VARCHAR(12) NOT NULL,
    `side` VARCHAR(4) NOT NULL,
    `qty` DOUBLE NOT NULL,
    `price` DOUBLE NOT NULL,
    `fee` DECIMAL(20,4) NOT NULL,
    `realized` DECIMAL(20,4) NOT NULL,
    `maker` TINYINT(1) NOT NULL DEFAULT 0,
    `time` INT NOT NULL,
    KEY `account` (`account_id`, `id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `trading_ledger` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `account_id` INT NOT NULL,
    `type` VARCHAR(16) NOT NULL,
    `amount` DECIMAL(20,4) NOT NULL,
    `note` VARCHAR(64) NULL,
    `time` INT NOT NULL,
    KEY `account` (`account_id`, `id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `trading_journal` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `account_id` INT NOT NULL,
    `symbol` VARCHAR(12) NOT NULL,
    `side` VARCHAR(5) NOT NULL,
    `qty` DOUBLE NOT NULL,
    `entry` DOUBLE NOT NULL,
    `exit` DOUBLE NOT NULL,
    `opened` INT NOT NULL,
    `closed` INT NOT NULL,
    `realized` DECIMAL(20,4) NOT NULL,
    `fees` DECIMAL(20,4) NOT NULL,
    `mfe` DECIMAL(20,4) NOT NULL DEFAULT 0,
    `mae` DECIMAL(20,4) NOT NULL DEFAULT 0,
    `wash` TINYINT(1) NOT NULL DEFAULT 0,
    `setup` VARCHAR(24) NULL,
    `emotion` VARCHAR(24) NULL,
    `notes` TEXT NULL,
    `snapshot` LONGTEXT NULL,
    KEY `account_closed` (`account_id`, `closed`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `trading_alerts` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `owner` VARCHAR(64) NOT NULL,
    `symbol` VARCHAR(12) NOT NULL,
    `kind` VARCHAR(8) NOT NULL,
    `cond` VARCHAR(5) NOT NULL,
    `value` DOUBLE NOT NULL DEFAULT 0,
    `tf` VARCHAR(4) NULL,
    KEY `owner` (`owner`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `trading_drawings` (
    `owner` VARCHAR(64) NOT NULL,
    `symbol` VARCHAR(12) NOT NULL,
    `data` LONGTEXT NOT NULL,
    PRIMARY KEY (`owner`, `symbol`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `trading_candles` (
    `symbol` VARCHAR(12) NOT NULL,
    `tf` VARCHAR(4) NOT NULL,
    `t` INT NOT NULL,
    `o` DOUBLE NOT NULL, `h` DOUBLE NOT NULL, `l` DOUBLE NOT NULL, `c` DOUBLE NOT NULL,
    `v` DOUBLE NOT NULL, `d` DOUBLE NOT NULL DEFAULT 0,
    PRIMARY KEY (`symbol`, `tf`, `t`),
    KEY `tf_t` (`tf`, `t`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `trading_market` (
    `symbol` VARCHAR(12) NOT NULL PRIMARY KEY,
    `price` DOUBLE NOT NULL, `anchor` DOUBLE NOT NULL, `last` DOUBLE NOT NULL,
    `prev_close` DOUBLE NOT NULL, `prev_high` DOUBLE NOT NULL, `prev_low` DOUBLE NOT NULL,
    `day_open` DOUBLE NOT NULL, `day_high` DOUBLE NOT NULL, `day_low` DOUBLE NOT NULL,
    `volume` DOUBLE NOT NULL, `delta` DOUBLE NOT NULL,
    `vwap_pv` DOUBLE NOT NULL, `vwap_volume` DOUBLE NOT NULL,
    `day_key` VARCHAR(10) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `trading_props` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `owner` VARCHAR(64) NOT NULL,
    `x` DOUBLE NOT NULL, `y` DOUBLE NOT NULL, `z` DOUBLE NOT NULL,
    `rx` DOUBLE NOT NULL, `ry` DOUBLE NOT NULL, `rz` DOUBLE NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
