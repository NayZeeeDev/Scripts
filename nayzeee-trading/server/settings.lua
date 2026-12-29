-- Server-only settings. This file is never sent to players, so webhook links are safe here.

ServerConfig = {}

ServerConfig.Logs = {
    -- Paste a Discord webhook link, or keep it out of this file by adding
    --   set trading_webhook "https://discord.com/api/webhooks/..."
    -- to server.cfg. Test it with: tradingadmin testlog
    webhook = GetConvar('trading_webhook', ''),

    -- Optional: a separate channel per kind of log. nil uses the link above, false turns that kind off.
    channels = {
        money    = nil,     -- deposits, withdrawals, payouts, challenge fees
        trades   = nil,     -- big wins and losses, liquidations
        accounts = nil,     -- sign-ups, closed accounts, challenges, PIN changes
        alerts   = nil,     -- things worth checking: unusual profit, limits hit, PIN lockouts
        admin    = nil,     -- tradingadmin commands
    },

    minTransfer   = 10000,    -- smaller deposits and withdrawals are not logged
    bigTrade      = 50000,    -- log a closed trade that won or lost at least this much
    unusualProfit = 250000,   -- alert when a player makes more than this in one day of trading
    identifiers   = true,     -- include the Rockstar license and Discord account
}

-- Where the profit tax goes. By default the money leaves the economy.
-- Examples for a government account:
--   exports['Renewed-Banking']:addAccountMoney('government', amount)
--   exports['qb-banking']:AddMoney('government', amount, 'Trading tax')
--   TriggerEvent('esx_addonaccount:getSharedAccount', 'society_government', function(account) account.addMoney(amount) end)
ServerConfig.onTax = function(src, amount)
end
