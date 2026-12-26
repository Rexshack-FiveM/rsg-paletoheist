-- In the bank: holding it up, burning through the gate and filling a bag.
local heldSince, askedAt = nil, 0
local spots = {}  -- [name of the animation] = where it starts
local BLOCKED = { 24, 25, 22, 23, 30, 31, 37, 44, 45, 73, 140, 141, 142, 257, 263, 264 }

local function harmless(ped)
    if not IsPedArmed(ped, 7) then return true end
    local weapon = GetSelectedPedWeapon(ped)
    for _, name in ipairs(Config.Harmless) do if joaat(name) == weapon then return true end end
    return false
end

---------------------------------------------------------------- the hold-up
local function holdup()
    heldSince, askedAt = nil, GetGameTimer()
    CreateThread(function()
        if not Bank.call('holdup') then askedAt = GetGameTimer() + 8000 end -- do not repeat the message all the time
    end)
end
local function watch()
    local ped, now = PlayerPedId(), GetGameTimer()
    if not Bank.inside or Bank.phase() ~= 'idle' or IsEntityDead(ped) then heldSince = nil return 300 end
    if harmless(ped) then heldSince = nil return 200 end
    if now < askedAt + 1500 then heldSince = nil return 0 end
    if IsPedShooting(ped) then holdup() return 0 end
    if not Bank.aiming() then heldSince = nil return 0 end
    heldSince = heldSince or now
    if now - heldSince >= Config.AimSeconds * 1000 then holdup() end
    return 0
end
CreateThread(function()
    while true do
        local ok, wait = pcall(watch)
        if not ok then print(('^1[rsg-paletoheist] %s^0'):format(wait)) wait = 5000 end
        Wait(wait)
    end
end)

---------------------------------------------------------------- the animations
-- Where the player has to stand for an animation, and which way they look.
local function spot(dict, anim)
    if spots[anim] then return spots[anim].pos, spots[anim].heading end
    local w = Paleto.work
    if not Bank.dict(dict) then return Paleto.back.pos, 0.0 end
    local pos = GetAnimInitialOffsetPosition(dict, anim, w.pos.x, w.pos.y, w.pos.z, 0.0, 0.0, w.turn, 0.0, 2)
    local rot = GetAnimInitialOffsetRotation(dict, anim, w.pos.x, w.pos.y, w.pos.z, 0.0, 0.0, w.turn, 0.0, 2)
    if #(pos - Paleto.back.pos) > Paleto.back.radius - 0.5 then pos, rot = Paleto.back.pos, vector3(0.0, 0.0, w.turn) end -- the server measures from there
    spots[anim] = { pos = pos, heading = rot.z }
    return pos, rot.z
end

local function walkTo(ped, pos, heading)
    TaskGoStraightToCoord(ped, pos.x, pos.y, pos.z, 1.5, 1500, heading, 0.1)
    local limit = GetGameTimer() + 1500
    while GetGameTimer() < limit and #(vector2(pos.x, pos.y) - GetEntityCoords(ped).xy) > 0.2 do Wait(0) end
end

-- A networked scene, so the others see it too.
local function act(ped, dict, anim, looped)
    local w = Paleto.work
    local scene = NetworkCreateSynchronisedScene(w.pos.x, w.pos.y, w.pos.z, 0.0, 0.0, w.turn, 2, false, looped, 1.0, 0.0, 1.0)
    NetworkAddPedToSynchronisedScene(ped, scene, dict, anim, 4.0, -4.0, 1, 0, 1000.0, 0)
    NetworkStartSynchronisedScene(scene)
    return scene
end

-- Keeps the player at work until alive() says no, or they stop, are knocked out or fall. Returns true when they stopped by themselves.
local function work(ped, alive)
    Bank.working = true
    local result
    while result == nil do
        Wait(0)
        for _, control in ipairs(BLOCKED) do DisableControlAction(0, control, true) end
        if Bank.dead() or IsPedRagdoll(ped) or IsDisabledControlJustPressed(0, 73) then result = true
        elseif not alive() then result = false end
    end
    Bank.working = false
    return result
end

local function finish(ped, scene)
    NetworkStopSynchronisedScene(scene)
    if not Bank.dead() then ClearPedTasks(ped) end
    SetPedCurrentWeaponVisible(ped, true, false, false, false)
end

---------------------------------------------------------------- the gate
local kicked = false
RegisterNetEvent('rsg-paletoheist:client:kick', function() kicked = true end)

local function burn()
    local ped, B = PlayerPedId(), Paleto.burn
    if not Bank.dict(B.dict) then return Bank.notify('err_generic', 'error') end
    local pos, heading = spot(B.dict, B.intro)
    walkTo(ped, pos, heading)
    kicked = false
    if not Bank.call('burn') then return ClearPedTasks(ped) end
    SetPedCurrentWeaponVisible(ped, false, false, false, false)
    local me, asked = GetPlayerServerId(PlayerId()), GetGameTimer()
    local scene = act(ped, B.dict, B.loop, true)
    local stopped = work(ped, function()
        if kicked then return false end
        return Bank.state.burnBy == me or GetGameTimer() - asked < 2000
    end)
    if stopped then Callback.await('stop') end
    if kicked and not stopped then
        NetworkStopSynchronisedScene(scene)
        scene = act(ped, B.dict, B.kick, false)
        local length = GetAnimDuration(B.dict, B.kick) * 1000
        local till = GetGameTimer() + math.min(length > 0 and length or 3000, 8000)
        while GetGameTimer() < till and not Bank.dead() do Wait(0) end
    end
    finish(ped, scene)
end

---------------------------------------------------------------- the safe
local function fill()
    local ped, F = PlayerPedId(), Paleto.fill
    if not Bank.dict(F.dict) then return Bank.notify('err_generic', 'error') end
    local res = Bank.call('fill')
    if not res then return end
    local place, bag = F.places[res.place]
    local pos, heading = spot(F.dict, place.ped)
    walkTo(ped, pos, heading)
    SetPedCurrentWeaponVisible(ped, false, false, false, false)
    local scene = act(ped, F.dict, place.ped, true)
    local model = Bank.model('p_ld_heist_bag_s_1')
    if model then
        bag = CreateObject(model, pos.x, pos.y, pos.z - 3.0, false, false, false)
        SetEntityCollision(bag, false, false)
        SetModelAsNoLongerNeeded(model)
        local own
        local limit = GetGameTimer() + 500
        repeat Wait(0) own = NetworkGetLocalSceneFromNetworkId(scene) until own ~= -1 or GetGameTimer() > limit
        if own ~= -1 then PlaySynchronizedEntityAnim(bag, own, place.bag, F.dict, 1000.0, 8.0, 0, 1000.0) end
    end
    local me, asked = GetPlayerServerId(PlayerId()), GetGameTimer()
    local stopped = work(ped, function()
        if Bank.phase() ~= 'vault' or Bank.run and Bank.run.full then return false end
        if GetGameTimer() - asked < 2500 then return true end
        for _, src in pairs(Bank.state.fill or {}) do if src == me then return true end end -- the server still counts them in
        return false
    end)
    if stopped then Callback.await('stop') end
    if bag and DoesEntityExist(bag) then DeleteEntity(bag) end
    finish(ped, scene)
end

---------------------------------------------------------------- the computer behind the counter: a puzzle of rsg-puzzles
-- A puzzle of rsg-puzzles. Waits for its end: 'solved', 'failed' or 'stopped', also when that resource is restarted meanwhile.
local function shared(id, at, reach)
    local how, done
    CreateThread(function()
        local ok, res = pcall(function() return exports['rsg-puzzles']:Play(id, { at = at, reach = reach }) end)
        how, done = ok and res, true
    end)
    while not done and GetResourceState('rsg-puzzles') == 'started' do Wait(50) end
    return how or 'stopped'
end

local HACK = 'anim_heist@hs3f@ig1_hack_keypad@arcade@male@'
local function hack()
    local ped, c = PlayerPedId(), Paleto.computer
    local res = Bank.call('hack')
    if not res then return end
    SetPedCurrentWeaponVisible(ped, false, false, false, false)
    if Bank.dict(HACK) then TaskPlayAnim(ped, HACK, 'hack_loop_var_01', 4.0, -4.0, -1, 1, 0.0, false, false, false) end
    shared(res.id, c, Config.Reach + 1.5)
    StopAnimTask(ped, HACK, 'hack_loop_var_01', 4.0)
    RemoveAnimDict(HACK)
    SetPedCurrentWeaponVisible(ped, true, false, false, false)
    Bank.call('hackDone')
end

---------------------------------------------------------------- the E key, and rsg-target next to it
local JOBS = {
    { id = 'gate', phase = 'held', prompt = 'prompt_gate', label = 'target_gate', icon = 'fa-solid fa-fire', run = burn, at = Paleto.doors.gate.pos,
        pos = function() return spot(Paleto.burn.dict, Paleto.burn.intro) end,
        can = function() return Bank.state.burnBy == nil end },
    { id = 'safe', phase = 'vault', prompt = 'prompt_safe', label = 'target_safe', icon = 'fa-solid fa-sack-dollar', run = fill, at = Paleto.work.pos + vector3(0.0, 0.0, 1.0),
        pos = function() return spot(Paleto.fill.dict, Paleto.fill.places[1].ped) end,
        can = function() return not (Bank.run and Bank.run.full) end },
    { id = 'computer', prompt = 'prompt_hack', label = 'target_hack', icon = 'fa-solid fa-computer', run = hack, at = Paleto.computer,
        pos = function() return Paleto.computer end, can = function() return Bank.state.hack == true end },
}
local function close(job, reach)
    if job.phase and Bank.phase() ~= job.phase or not Bank.free() or not job.can() then return false end
    local at, pos = GetEntityCoords(PlayerPedId()), job.pos()
    if job.id == 'safe' then -- two people work here, so the second place counts as well
        local other = spot(Paleto.fill.dict, Paleto.fill.places[2].ped)
        if #(vector2(at.x, at.y) - vector2(other.x, other.y)) < reach then return true end
    end
    return #(vector2(at.x, at.y) - vector2(pos.x, pos.y)) < reach
end

CreateThread(function()
    while true do
        local found
        if Bank.inside then for _, job in ipairs(JOBS) do if close(job, Config.Reach) then found = job end end end
        if found then
            Bank.help(found.prompt)
            if IsControlJustPressed(0, 38) then
                CreateThread(function() Bank.doing(found.run) end)
                Wait(500)
            end
            Wait(0)
        else
            Wait(Bank.inside and 200 or 700)
        end
    end
end)

local zones = {}
local function dropZones()
    if GetResourceState('rsg-target') == 'started' then for _, id in ipairs(zones) do exports['rsg-target']:removeZone(id) end end
    zones = {}
end
CreateThread(function()
    while true do
        Wait(1000)
        local want = Config.UseTarget and Bank.inside and GetResourceState('rsg-target') == 'started'
        if not want and zones[1] then dropZones()
        elseif want and not zones[1] then
            for _, job in ipairs(JOBS) do
                zones[#zones + 1] = exports['rsg-target']:addSphereZone({ coords = job.at, radius = 0.9, name = 'rsg-paletoheist-' .. job.id, options = {
                    { name = 'paletoheist_' .. job.id, label = L(job.label), icon = job.icon, distance = Config.Reach + 1.0,
                        canInteract = function() return close(job, Config.Reach + 0.8) end, onSelect = function() Bank.doing(job.run) end },
                } })
            end
        end
    end
end)
AddEventHandler('onClientResourceStop', function(res) if res == 'rsg-target' then zones = {} end end)
AddEventHandler('onResourceStop', function(res) if res == GetCurrentResourceName() then dropZones() end end)
