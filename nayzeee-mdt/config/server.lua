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

    -- Fines: 'auto' = an invoice from the billing script that runs, else the bank account.
    -- 'nayzeee-billing' | 'okokBilling' | 'tgg-billing' | 'esx_billing' | 'bank' | 'record' (only write it down)
    fines = 'auto',
    -- Where paid fines go: 'auto' | 'nayzeee-banking' | 'qb-banking' | 'Renewed-Banking' | 'okokBanking' | 'fd_banking' | 'qb-management' | 'esx_addonaccount'
    -- | 'op-policejob' | 'nn_policejob' | 'none'
    society = 'auto',
    -- Jail: 'auto' | 'nayzeee-police' | 'xt-prison' | 'rcore_prison' | 'pickle_prisons' | 'op-policejob' | 'nn_policejob' | 'wasabi_police_v2'
    -- | 'qb-prison' | 'esx_jail' | 'custom' | 'none'
    jail = 'auto',
    -- Impound: garage scripts are handled in config/integrations.lua. These two are for anything extra you want to do.
    -- data = { plate, owner, lot, fee, holdUntil, reason, officer }. The events nayzeee-mdt:impounded and nayzeee-mdt:released
    -- carry the same data, and exports['nayzeee-mdt']:IsImpounded(plate) answers true or false.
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
