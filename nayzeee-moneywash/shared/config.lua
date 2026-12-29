--[[ Every banknote, bundle and stack that is shown inside a facility. Change models here, nothing else has to be touched.
     A name that is not streamed on your server is skipped and the next one in the list is used. Sizes are measured in
     game, so any model sits flush on its shelf and models that are too large for a spot are left out. ]]

Config.MoneyProps = {
    -- single notes and small loose piles: tumbling in the drum, running through the counter
    loose = { 'prop_anim_cash_note', 'prop_anim_cash_pile_01', 'prop_anim_cash_pile_02' },
    note  = { 'prop_anim_cash_note' },
    -- strapped bundles: hopper, packing table, in the hand
    bundle = { 'prop_cash_pile_01', 'prop_cash_pile_02', 'bkr_prop_money_wrapped_01' },
    -- shelves, cage, safe, overflow on the table
    bulk = { 'bkr_prop_moneypack_01', 'bkr_prop_moneypack_02', 'bkr_prop_moneypack_03', 'hei_prop_heist_cash_pile', 'bkr_prop_bkr_cashpile_01', 'bkr_prop_bkr_cashpile_04' },

    -- true: the models below are tried first, the native ones above stay as the fallback
    useBzzStacks = false,
    bzz = {
        loose = {},
        note = {},
        bundle = {},
        bulk = { 'bzzz_money_crate_c' },    -- put the exact names of your pack here
    },

    perShelf  = 8,                                                  -- stacks on one shelf at most
    drumNotes = { washer_mk1 = 7, washer_mk2 = 9, washer_ind = 12 }, -- loose bills in one drum
    drawNotes = 14.0,                                               -- metres: further away the bills in the drum do not move
}

--- Names for one use, in the order they are tried
function Config.MoneyModels(use)
    local M, out = Config.MoneyProps, {}
    if M.useBzzStacks then for _, m in ipairs(M.bzz[use] or {}) do out[#out + 1] = m end end
    for _, m in ipairs(M[use] or {}) do out[#out + 1] = m end
    return out
end
