-- Ambulance scripts (server). down(src) -> 'down' | 'dead' | nil    facts(src, id) -> short texts for the patient file
Ambulance = {}
local function add(name, a) Kit.Add('ambulance', name, a) end

-- it has its own calls and its own board (see install/nayzeee-ambulance.md)
add('nayzeee-ambulance', {
    from = 'yours', own = true, needs = { 'GetState' },
    down = function(src)
        local s = exports['nayzeee-ambulance']:GetState(src)
        if type(s) == 'table' then s = s.state end
        if s == 'dead' then return 'dead' end
        if s and s ~= 'alive' then return 'down' end
    end
})

local OP = { injured = 'Injured', knockout = 'Knocked out', laststand = 'In last stand', dead = 'Dead' }
add('op-ambulancejob', {
    from = 'docs', needs = { 'GetMedicalStateName', 'getPlayerInsuranceStatus' },
    down = function(src)
        local s = exports['op-ambulancejob']:GetMedicalStateName(src)
        if s == 'dead' then return 'dead' end
        if s == 'laststand' or s == 'knockout' then return 'down' end
    end,
    facts = function(src)
        local s = OP[exports['op-ambulancejob']:GetMedicalStateName(src)]
        return s and { s } or {}
    end
})

add('wasabi_ambulance_v2', {
    from = 'docs', needs = { 'isPlayerDead', 'isPlayerInDistress' },
    down = function(src) return exports['wasabi_ambulance_v2']:isPlayerDead(src) == true and 'down' or nil end,
    facts = function(src) return exports['wasabi_ambulance_v2']:isPlayerInDistress(src) == true and { 'Asked for help' } or {} end
})
add('wasabi_ambulance', {
    from = 'docs', needs = { 'isPlayerDead' },
    down = function(src) return exports['wasabi_ambulance']:isPlayerDead(src) == true and 'down' or nil end
})
add('esx_death', {
    from = 'source', needs = { 'IsDead' },
    down = function(src) return exports['esx_death']:IsDead(src) == true and 'dead' or nil end
})

-- any other one, nn_ambulancejob, qbx_medical, qb-ambulancejob and esx_ambulancejob included:
-- QBCore and Qbox write it on the character, most others set a state on the player
add('framework', {
    always = true, from = 'source',
    down = function(src)
        local meta = Bridge.Metadata(src)
        if meta.isdead == true then return 'dead' end
        if meta.inlaststand == true then return 'down' end
        local s = Player(src).state
        if s.isDead == true or s.dead == true or s.isdead == true then return 'dead' end
        if s.inlaststand == true or s.inLastStand == true or s.laststand == true then return 'down' end
    end
})

function Ambulance.Down(src)
    local ok, state = Kit.Run(Kit.Get('ambulance'), 'down', src)
    return ok and state or nil
end

-- how an online patient is doing, for the patient file
function Ambulance.Condition(id)
    local src = Bridge.SourceOf(id)
    if not src then return nil end
    local a, state = Kit.Get('ambulance'), Ambulance.Down(src)
    local ok, facts = Kit.Run(a, 'facts', src, id)
    local list = ok and type(facts) == 'table' and facts or {}
    if #list == 0 and state then list[1] = state == 'dead' and 'Unconscious, no pulse' or 'Down' end
    return #list > 0 and table.concat(list, ', ') or nil
end

-- ═══════════════════════════════════════════════════════════
--  SOMEBODY IS ON THE GROUND
-- ═══════════════════════════════════════════════════════════
local down = {}             -- [src] = { since, call }
local function up(src, d)
    down[src] = nil
    local c = d.call and Dispatch.calls[d.call]
    if not c then return end
    if not next(c.units) then return Dispatch.Close(c.id, 'Dispatch') end
    c.notes[#c.notes + 1] = { by = 'Dispatch', text = 'They are up again.', at = os.time() }
    Dispatch.Changed(c)
end

local function report(src, d)
    local cfg, s = Config.Integrations.downed, Staff[src]
    local pos = GetEntityCoords(GetPlayerPed(src))
    if s and s.onDuty and cfg.officers then
        d.call = Dispatch.Create({
            service = 'all', code = '10-99', title = (s.service == 'ems' and 'Medic down: ' or 'Officer down: ') .. Tag(s) .. ' ' .. s.name, message = 'They are on the ground and do not answer the radio.',
            priority = 1, x = pos.x, y = pos.y, z = pos.z, caller = s.name, source = 'downed'
        })
    elseif cfg.everyone then
        local near = Dispatch.Near('ems', pos, 40.0, 180)         -- a call for this spot is already open
        if near then d.call = nil return end
        d.call = Dispatch.Create({
            service = 'ems', code = '10-52', title = 'Person down', message = 'Somebody is on the ground and not moving.', priority = 1, x = pos.x, y = pos.y, z = pos.z, caller = 'Bystander', source = 'downed'
        })
    end
end

CreateThread(function()
    local cfg = Config.Integrations.downed
    if not cfg or not (cfg.everyone or cfg.officers) then return end
    while true do
        Wait(3000)
        local a = DB.ready and next(Staff) and Kit.Get('ambulance')
        if a and not a.own then
            for _, p in ipairs(GetPlayers()) do
                local src = tonumber(p)
                local ok, state = Kit.Run(a, 'down', src)
                local d = down[src]
                if ok and state then
                    if not d then d = { since = os.time() } down[src] = d end
                    if not d.told and os.time() - d.since >= cfg.wait then d.told = true report(src, d) end
                elseif ok and d then up(src, d) end
            end
        end
    end
end)
AddEventHandler('playerDropped', function() down[source] = nil end)
