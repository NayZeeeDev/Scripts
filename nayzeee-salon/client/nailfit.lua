-- /nailfit: move the nails on your own hands until they sit right, then save it for
-- everyone who plays the same character model. Both hands move together.
local FINGERS = { 'Thumb', 'Index', 'Middle', 'Ring', 'Little' }

local function copy(fit) local o = {}; for sex, list in pairs(fit) do o[sex] = {}; for i, v in ipairs(list) do o[sex][i] = { v[1], v[2], v[3], v[4] } end end return o end

function Nails.tune()
    if Nails.trial or C.busy or Svc.active then return end
    local me = PlayerPedId()
    local m = GetEntityModel(me)
    if m ~= joaat('mp_f_freemode_01') and m ~= joaat('mp_m_freemode_01') then return Toast('Use a normal character for this.') end
    local trial, sex = copy(GlobalState.nzNailFit or Config.Nails.fit), Nails.sex(me)
    Nails.trial, C.busy = trial, true
    Interact.refresh()
    Nails.preview = { me, LocalPlayer.state.nzNails or { s = 'almond', c = 'classic_red', l = 17 }, 10 }
    Nails.scan()
    Anim(me, 'show')
    Wait(900)
    local finger, side, save = 2, false, nil
    local first = true
    while save == nil do
        local f = Nails.frames(me)[finger]
        -- From above to line it up, from the side to set how high it sits.
        local pos = f.p + f.dir * 0.006 + (side and f.right * 0.13 + f.nor * 0.02 or f.nor * 0.13 - f.dir * 0.03)
        local rot = Stage.lookRot(pos, f.p + f.dir * 0.006)
        if first then Stage.open(pos, rot, 24.0); first = false else SetCamCoord(Stage.cam, pos.x, pos.y, pos.z); SetCamRot(Stage.cam, rot.x, rot.y, rot.z, 2) end
        Stage.frame()
        local v, step, moved = trial[sex][finger], GetFrameTime() * (IsDisabledControlPressed(0, 21) and 1.2 or 5.0), false
        for _, k in ipairs({ { 172, 1, 1 }, { 173, 1, -1 }, { 10, 2, 1 }, { 11, 2, -1 }, { 174, 4, -4 }, { 175, 4, 4 }, { 44, 3, -1 }, { 38, 3, 1 } }) do
            if IsDisabledControlPressed(0, k[1]) then v[k[2]] = v[k[2]] + k[3] * step; moved = true end
        end
        if moved then Nails.refit() end
        if Stage.wheel ~= 0 then finger = (finger - 1 - Stage.wheel) % 5 + 1 end
        if IsDisabledControlJustPressed(0, 22) then side = not side end
        if Stage.enter then save = true elseif IsDisabledControlJustPressed(0, 194) then save = false end
        Guide({ title = ('%s nail'):format(FINGERS[finger]), hint = 'Hold Shift to move slowly. Both hands move together', rows = {
            { 'Mouse wheel', 'Next finger' }, { 'Space', side and 'View from above' or 'View from the side' }, { 'Up / Down', ('Along, %.1f mm'):format(v[1]) }, { 'Page Up / Down', ('Height, %.1f mm'):format(v[2]) },
            { 'Q / E', ('Across, %.1f mm'):format(v[3]) }, { 'Left / Right', ('Tilt, %.0f°'):format(v[4]) }, { 'Enter', 'Save for everyone' }, { 'Backspace', 'Cancel' } } })
        Wait(0)
    end
    Guide(nil)
    StopAnim(me, 'show')
    Stage.close()
    if save and Call('nails:fit', { fit = trial }) then
        Toast('Saved. Everyone sees this fit now.')
        local rows = {}
        for _, x in ipairs(trial[sex]) do rows[#rows + 1] = ('{ %.1f, %.1f, %.1f, %.0f }'):format(x[1], x[2], x[3], x[4]) end
        print(('[nayzeee-salon] Config.Nails.fit.%s = { %s }'):format(sex, table.concat(rows, ', ')))
    end
    Nails.trial, Nails.preview, C.busy = nil, nil, false
    Nails.refit()
    Nails.scan()
end
