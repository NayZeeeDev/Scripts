--[[
    NAYZEEE RADIO LIST · server config (never sent to players)
]]

ServerConfig = {}

-- Return an image URL for a player's portrait, or nil to use the in-game
-- headshot / monogram. Called once when a player joins a channel.
-- Examples: a mugshot your MDT saved, a Discord avatar you cache yourself.
--
--   ServerConfig.GetAvatar = function(src, identifier, info)
--       local p = exports.qbx_core:GetPlayer(src)
--       return p and p.PlayerData.metadata.mugshot or nil
--   end
ServerConfig.GetAvatar = function(src, identifier, info)
    return nil
end

-- Extra check for /channelname on top of Config.ChannelNames (return false to deny).
ServerConfig.CanRenameChannel = function(src, channel, newName)
    return true
end

-- Called for admin actions so you can log them (Discord webhook, txAdmin...).
ServerConfig.LogAdmin = function(src, action, data)
    if Config.Debug then
        print(('[nayzeee-radiolist] admin %s (%s): %s %s'):format(GetPlayerName(src) or '?', src, action, json.encode(data or {})))
    end
end

-- ═══════════════════════════════════════════════════════════════════
-- Discord webhook logs. Put the URL in server.cfg so it never sits in a
-- file you share:   set nzrl_webhook "https://discord.com/api/webhooks/..."
-- ═══════════════════════════════════════════════════════════════════
ServerConfig.Webhook = {
    url = GetConvar('nzrl_webhook', ''),
    name = 'NAYZEEE Radio List',
    events = {
        admin = true,     -- monitor, kick, move, rename
        panic = true,
        locks = true,     -- lock / unlock / password / requests
        tags = true,
        renames = true,   -- /channelname
        joins = false,    -- every join / leave (busy servers: leave off)
    },
}
