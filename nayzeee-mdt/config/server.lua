-- Server only: players can never read this file.
Config.Server = {
    -- Discord webhooks, '' = off
    webhooks = {
        records  = '',   -- reports, warrants, BOLOs, charges
        justice  = '',   -- fines and jail
        ems      = '',   -- signed care reports, addenda
        cctv     = '',   -- cameras added, changed, removed
        security = ''    -- remote sign-ins
    },
    webhookName = 'Mobile data terminal',

    -- Fines: 'auto' = nayzeee-billing invoice if it runs, else the bank account.
    -- 'billing' | 'bank' | 'record' (only write it down)
    fines = 'auto',
    -- Where paid fines go: 'auto' | 'nayzeee-banking' | 'qb-banking' | 'Renewed-Banking' | 'okokBanking' | 'qb-management' | 'esx_addonaccount' | 'none'
    society = 'auto',
    -- Jail: 'auto' | 'nayzeee-police' | 'xt-prison' | 'rcore_prison' | 'pickle_prisons' | 'qb-prison' | 'esx_jail' | 'custom' | 'none'
    jail = 'auto',
    -- Impound: called when a car is held or given back. data = { plate, owner, lot, fee, holdUntil, reason, officer }
    -- Use them to tell your garage script. The events nayzeee-mdt:impounded and nayzeee-mdt:released carry the same data,
    -- and exports['nayzeee-mdt']:IsImpounded(plate) answers true or false.
    onImpound = function(data)
        -- MySQL.update('UPDATE owned_vehicles SET stored = 2 WHERE plate = ?', { data.plate })
    end,
    onRelease = function(data)
    end,

    customJail = function(target, months, officer, reason)
        -- exports['my_jail']:Jail(target, months)
        return false     -- return true when the player was sent to jail
    end
}
