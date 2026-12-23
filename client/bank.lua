-- The bank: its people, the doors, the vault, the torch and the bell. Every game has its own copy of all this and acts out what the server
-- says, so nothing here is worth cheating with.
local PEOPLE = 'missheistpaletoscore2mcs_2_pt1'
local SHOWN = 60.0           -- metres from which it all exists
local ALARM = 'PALETO_BAY_SCORE_ALARM'
local group = select(2, AddRelationshipGroup('RSG_PALETO_BANK'))
SetRelationshipBetweenGroups(3, group, joaat('PLAYER'))
local people, look, scene = {}, nil, nil      -- look: 'idle', 'fall' or 'down'
local gate, vault = nil, nil                  -- { obj, look }; { obj, heading }
local making, bell, torch, lookedAt = false, false, nil, 0

---------------------------------------------------------------- people
local function clearPeople()
    for _, p in ipairs(people) do if DoesEntityExist(p.ped) then DeleteEntity(p.ped) end end
    people, look, scene = {}, nil, nil
end

local function makePeople()
    clearPeople()
    if not Bank.dict(PEOPLE) then return end
    local at = Paleto.scene.pos
    for _, d in ipairs(Paleto.people) do
        local model = Bank.model(d.model)
        local ped = model and CreatePed(26, model, at.x, at.y, at.z, 0.0, false, true) or 0
        if ped ~= 0 then
            people[#people + 1] = { ped = ped, anim = d.anim }
            SetEntityAsMissionEntity(ped, true, true)
            SetBlockingOfNonTemporaryEvents(ped, true)
            SetPedRelationshipGroupHash(ped, group)
            SetPedCanRagdollFromPlayerImpact(ped, false)
            SetEntityInvincible(ped, true) -- nobody has to be hurt here
        end
        if model then SetModelAsNoLongerNeeded(model) end
    end
end

local function play(name, from, looped)
    local at = Paleto.scene
    scene = CreateSynchronizedScene(at.pos.x, at.pos.y, at.pos.z, 0.0, 0.0, at.turn, 2)
    SetSynchronizedSceneLooped(scene, looped)
    for _, p in ipairs(people) do
        if DoesEntityExist(p.ped) then TaskSynchronizedScene(p.ped, scene, PEOPLE, name .. p.anim, 4.0, -4.0, 1, 0, 1000.0, 0) end
    end
    if from > 0.0 then SetSynchronizedScenePhase(scene, from) end
end

local function showPeople(s)
    if s.phase == 'closed' then
        if people[1] then clearPeople() end
        return
    end
    if making then return end
    if not people[1] or s.phase == 'idle' and look ~= 'idle' and look ~= nil then
        making = true
        local ok, err = pcall(makePeople)
        making = false
        if not ok then print(('^1[rsg-paletoheist] %s^0'):format(err)) end
        if not people[1] then return end
    end
    if s.phase == 'idle' then
        if look ~= 'idle' then look = 'idle' play('start_loop_', 0.0, true) end
    elseif look == 'idle' then
        look = 'fall'
        play('walk_in_bank_', Paleto.shotAt, false)
    elseif look == nil or look == 'fall' and (not IsSynchronizedSceneRunning(scene) or GetSynchronizedScenePhase(scene) >= 0.99) then
        look = 'down'
        play('end_loop_', 0.0, true)
    end
end

-- True when the player aims at one of these people.
function Bank.aiming()
    local player = PlayerId()
    for _, p in ipairs(people) do
        if DoesEntityExist(p.ped) and (IsPlayerFreeAimingAtEntity(player, p.ped) or IsPlayerTargettingEntity(player, p.ped)) then return true end
    end
    return false
end

---------------------------------------------------------------- doors
local function door(d, locked, ratio) SetStateOfClosestDoorOfType(joaat(d.model), d.pos.x, d.pos.y, d.pos.z, locked, ratio, false) end

local function showDoors(s)
    local D = Paleto.doors
    for _, d in ipairs(D.front) do door(d, false, 0.0) end
    door(D.counter, s.phase == 'idle', 0.0)
    door(D.inner, true, -1.0)
end

-- The big round door swings open when the bank is held up, as the story has it.
local function showVault(s)
    local d = Paleto.doors.vault
    local want = s.phase == 'idle' and d.shut or d.open
    if not vault or not DoesEntityExist(vault.obj) then
        local obj = GetClosestObjectOfType(d.pos.x, d.pos.y, d.pos.z, 2.0, joaat(d.model), false, false, false)
        if obj == 0 then return end
        vault = { obj = obj, heading = want }
        FreezeEntityPosition(obj, true)
        SetEntityHeading(obj, want)
    elseif vault.heading ~= want then
        local v, from = vault, vault.heading
        v.heading = want
        CreateThread(function()
            local start = GetGameTimer()
            while vault == v and v.heading == want and DoesEntityExist(v.obj) do
                local part = math.min(1.0, (GetGameTimer() - start) / 3000)
                SetEntityHeading(v.obj, from + (want - from) * part)
                if part >= 1.0 then return end
                Wait(0)
            end
        end)
    end
end

-- The gate in front of the vault. As in the story, the one of the map is hidden and a copy takes its place, because only that can be kicked in.
local function dropGate()
    if not gate then return end
    local d = Paleto.doors.gate
    RemoveModelHide(d.pos.x, d.pos.y, d.pos.z, 2.0, joaat(d.model), false)
    if DoesEntityExist(gate.obj) then DeleteEntity(gate.obj) end
    gate = nil
end
local function playGate(anim, from)
    local at = Paleto.work
    gate.scene = CreateSynchronizedScene(at.pos.x, at.pos.y, at.pos.z, 0.0, 0.0, at.turn, 2)
    SetSynchronizedSceneLooped(gate.scene, false)
    SetSynchronizedSceneHoldLastFrame(gate.scene, true)
    PlaySynchronizedEntityAnim(gate.obj, gate.scene, anim, Paleto.burn.dict, 1000.0, 8.0, 0, 1000.0)
    SetSynchronizedScenePhase(gate.scene, from)
    ForceEntityAiAndAnimationUpdate(gate.obj)
end
local function showGate(s)
    if making then return end
    local open = s.phase == 'vault'
    -- 'over' and 'closed' come after both: the server says how far the gate was burned.
    if s.phase == 'over' or s.phase == 'closed' then open = s.burn >= 100 end
    if not gate or not DoesEntityExist(gate.obj) then
        making = true
        local d = Paleto.doors.gate
        local model = Bank.dict(Paleto.burn.dict) and Bank.model(d.model)
        making = false
        if not model then return end
        CreateModelHide(d.pos.x, d.pos.y, d.pos.z, 2.0, model, false)
        gate = { obj = CreateObjectNoOffset(model, d.pos.x, d.pos.y, d.pos.z, false, false, false), open = open }
        SetModelAsNoLongerNeeded(model)
        playGate(open and Paleto.burn.gateKick or Paleto.burn.gateShut, open and 0.99 or 0.0)
    elseif gate.open ~= open then
        gate.open = open
        playGate(open and Paleto.burn.gateKick or Paleto.burn.gateShut, 0.0)
    end
end

---------------------------------------------------------------- the torch, in the hand of whoever is burning
local function dropTorch()
    if not torch then return end
    if torch.fx then StopParticleFxLooped(torch.fx, false) end
    StopSound(torch.sound)
    ReleaseSoundId(torch.sound)
    if DoesEntityExist(torch.obj) then DeleteEntity(torch.obj) end
    torch = nil
end
local function showTorch(s)
    local player = s.burnBy and GetPlayerFromServerId(s.burnBy) or -1
    local ped = player ~= -1 and GetPlayerPed(player) or 0
    if torch and torch.ped ~= ped then dropTorch() end
    if ped == 0 then return end
    if not torch then
        if making then return end
        making = true
        local model = Bank.model('prop_tool_blowtorch')
        local fx = Bank.ptfx('scr_paletoscore')
        making = false
        if not model or not Bank.near then return end
        local at = GetEntityCoords(ped)
        torch = { ped = ped, obj = CreateObject(model, at.x, at.y, at.z - 5.0, false, false, false), sound = GetSoundId() }
        SetModelAsNoLongerNeeded(model)
        SetEntityCollision(torch.obj, false, false)
        AttachEntityToEntity(torch.obj, ped, GetPedBoneIndex(ped, 60309), 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, false, false, false, false, 2, true, 0)
        if fx then
            UseParticleFxAsset('scr_paletoscore')
            torch.fx = StartParticleFxLoopedOnEntity('cs_paleto_blowtorch', torch.obj, 0.05, 0.0, 0.58, 0.0, 0.0, 0.0, 1.0, false, false, false)
        end
        PlaySoundFromEntity(torch.sound, 'PS2A_WELDTORCH_MASTER', torch.obj, 0, false, 0)
    end
end

---------------------------------------------------------------- the bell
local function ring(on)
    if on and not bell then
        if PrepareAlarm(ALARM) then
            StartAlarm(ALARM, false)
            bell = true
        end
    elseif not on and bell then
        StopAlarm(ALARM, true)
        bell = false
    end
end

local function leave()
    clearPeople()
    dropTorch()
    dropGate()
    if vault and DoesEntityExist(vault.obj) then SetEntityHeading(vault.obj, Paleto.doors.vault.shut) end
    vault = nil
    ring(false)
    ReleaseNamedScriptAudioBank('PS2A_Enter_Bank')
    ReleaseNamedScriptAudioBank('PS2A_Enter_Bank_2')
    RemoveAnimDict(PEOPLE)
    RemoveAnimDict(Paleto.burn.dict)
end

local function step()
    local pos, s = GetEntityCoords(PlayerPedId()), Bank.state
    if not s or #(pos - Paleto.centre) > SHOWN or exports['rsg-core']:GetPlayerData() == nil then
        if Bank.near then
            Bank.near, Bank.inside = false, false
            leave()
        end
        return 1000
    end
    Bank.near = true
    Bank.inside = Bank.indoors(pos)
    if GetGameTimer() - lookedAt > 3000 or Bank.doorsFor ~= s.phase then
        lookedAt, Bank.doorsFor = GetGameTimer(), s.phase
        RequestScriptAudioBank('PS2A_Enter_Bank', false, -1)
        RequestScriptAudioBank('PS2A_Enter_Bank_2', false, -1)
        showDoors(s)
    end
    showPeople(s)
    showVault(s)
    showGate(s)
    showTorch(s)
    ring(s.alarm)
    return 300
end

CreateThread(function()
    while true do
        local ok, wait = pcall(step)
        if not ok then
            print(('^1[rsg-paletoheist] %s^0'):format(wait))
            making, wait = false, 5000
        end
        Wait(wait)
    end
end)

AddEventHandler('onResourceStop', function(res) if res == GetCurrentResourceName() then leave() end end)
