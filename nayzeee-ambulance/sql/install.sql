-- NAYZEEE AMBULANCE - database (the script also creates these tables by itself on first start)

CREATE TABLE IF NOT EXISTS `ems_departments` (
    `id`         INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `name`       VARCHAR(48)  NOT NULL,
    `label`      VARCHAR(64)  NOT NULL,
    `job`        VARCHAR(48)  DEFAULT NULL,
    `ranks`      LONGTEXT     NOT NULL,
    `settings`   LONGTEXT     DEFAULT NULL,
    `created_at` TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    UNIQUE KEY `uq_ems_departments_name` (`name`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `ems_points` (
    `id`         INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `department` INT UNSIGNED NOT NULL,
    `type`       VARCHAR(24)  NOT NULL,
    `label`      VARCHAR(64)  DEFAULT NULL,
    `x` DOUBLE NOT NULL, `y` DOUBLE NOT NULL, `z` DOUBLE NOT NULL, `h` DOUBLE NOT NULL DEFAULT 0,
    `data`       LONGTEXT     DEFAULT NULL,
    PRIMARY KEY (`id`),
    KEY `ix_ems_points_department` (`department`),
    CONSTRAINT `fk_ems_points_department` FOREIGN KEY (`department`) REFERENCES `ems_departments` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `ems_patients` (
    `identifier` VARCHAR(80) NOT NULL,
    `state`      VARCHAR(12) NOT NULL DEFAULT 'healthy',
    `clock`      INT         NOT NULL DEFAULT 0,
    `injuries`   LONGTEXT    NOT NULL,
    `updated_at` TIMESTAMP   NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`identifier`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `ems_treatments` (
    `id`         INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `medic`      VARCHAR(80) NOT NULL,
    `patient`    VARCHAR(80) DEFAULT NULL,
    `treatment`  VARCHAR(24) NOT NULL,
    `region`     VARCHAR(16) DEFAULT NULL,
    `score`      TINYINT UNSIGNED NOT NULL DEFAULT 0,
    `pay`        INT NOT NULL DEFAULT 0,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    KEY `ix_ems_treatments_medic` (`medic`, `created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `ems_donations` (
    `identifier` VARCHAR(80) NOT NULL,
    `last_at`    BIGINT      NOT NULL,
    `total_ml`   INT UNSIGNED NOT NULL DEFAULT 0,
    `count`      INT UNSIGNED NOT NULL DEFAULT 0,
    PRIMARY KEY (`identifier`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `ems_checkins` (
    `id`         INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `department` INT UNSIGNED DEFAULT NULL,
    `ticket`     VARCHAR(8)  NOT NULL,
    `identifier` VARCHAR(80) NOT NULL,
    `priority`   VARCHAR(12) NOT NULL,
    `outcome`    VARCHAR(16) DEFAULT NULL,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    KEY `ix_ems_checkins_created` (`created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `ems_pharmacy_orders` (
    `id`         INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `identifier` VARCHAR(80) NOT NULL,
    `lines`      TEXT        NOT NULL,
    `total`      INT UNSIGNED NOT NULL,
    `account`    VARCHAR(12) NOT NULL,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    KEY `ix_ems_orders_identifier` (`identifier`, `created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
