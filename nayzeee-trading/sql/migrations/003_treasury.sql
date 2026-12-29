CREATE TABLE IF NOT EXISTS `trading_treasury` (
    `owner` VARCHAR(64) NOT NULL PRIMARY KEY,
    `money_in` DECIMAL(20,2) NOT NULL DEFAULT 0,
    `money_out` DECIMAL(20,2) NOT NULL DEFAULT 0,
    `taxed_profit` DECIMAL(20,2) NOT NULL DEFAULT 0,
    `tax_paid` DECIMAL(20,2) NOT NULL DEFAULT 0,
    `day_key` VARCHAR(10) NULL,
    `day_in` DECIMAL(20,2) NOT NULL DEFAULT 0,
    `day_out` DECIMAL(20,2) NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

INSERT IGNORE INTO `trading_treasury` (`owner`, `money_in`, `money_out`, `taxed_profit`)
SELECT t.`owner`, t.`put_in`, t.`taken_out`, GREATEST(0, t.`taken_out` - t.`put_in`) FROM (
    SELECT a.`owner`, SUM(IF(l.`type` = 'deposit', l.`amount`, 0)) AS `put_in`, SUM(IF(l.`type` IN ('withdraw', 'payout'), -l.`amount`, 0)) AS `taken_out`
    FROM `trading_ledger` l JOIN `trading_accounts` a ON a.`id` = l.`account_id`
    WHERE l.`type` IN ('deposit', 'withdraw', 'payout') GROUP BY a.`owner`
) t;
