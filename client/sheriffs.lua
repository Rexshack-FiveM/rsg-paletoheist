-- The sheriffs. The server asks one of the crew's games to make a wave. After that, every game runs the sheriffs it owns.
local S = Config.Sheriffs
local group = select(2, AddRelationshipGroup('RSG_PALETO_SHERIFF'))
SetRelationshipBetweenGroups(0, group, group)
SetRelationshipBetweenGroups(3, group, joaat('PLAYER')) -- they only go after the crew, see below
local since = {}  -- [net] = when this game first saw them

local function entity(net)
    if net and NetworkDoesNetworkIdExist(net) then
        local ent = NetworkGetEntityFromNetworkId(net)
        if ent ~= 0 and DoesEntityExist(ent) then return ent end
    end
end

local function arm(ped)
    SetEntityAsMissionEntity(ped, true, true)
    SetPedRelationshipGroupHash(ped, group)
    SetPedDropsWeaponsWhenDead(ped, false)
    SetPedMoney(ped, 0)
    SetPedMaxHealth(ped, 200)
    SetEntityHealth(ped, S.health)
    SetPedSuffersCriticalHits(ped, true)
    GiveWeaponToPed(ped, joaat(S.weapons[math.random(#S.weapons)]), 250, false, true)
    SetPedAccuracy(ped, S.accuracy)
    SetPedCombatAttributes(ped, 0, true)  -- uses cover
    SetPedCombatAttributes(ped, 5, true)  -- fights armed people
    SetPedCombatAttributes(ped, 46, true) -- never gives up
    SetPedFleeAttributes(ped, 0, false)
end

-- A road out of sight, not too close and not too far away.
local function road()
    local c, turn = Paleto.front, math.random() * 6.28
    for n = 1, 48 do
        local a = turn + n * 0.785 -- eight directions, a little further along the road each time round
        local ok, at, heading = GetNthClosestVehicleNodeWithHeading(c.x + math.cos(a) * 150.0, c.y + math.sin(a) * 150.0, c.z, n // 8 + 1, 1, 3.0, 0)
        local d = ok and #(at - c)
        if d and d > 90.0 and d < 250.0 and not IsSphereVisible(at.x, at.y, at.z, 4.0) and not IsPositionOccupied(at.x, at.y, at.z, 4.0, false, true, true, false, false, 0, false) then
            return at, heading
        end
    end
end

RegisterNetEvent('rsg-paletoheist:client:sheriffs', function(d)
    local car, model = Bank.model(S.car), Bank.model(S.model)
    if not car or not model then return end
    local ents, drivers = {}, {}
    for i = 1, d.cars do
        local stop = Paleto.stops[((d.wave - 1) * d.cars + i - 1) % #Paleto.stops + 1]
        local at, heading = road()
        local veh = at and CreateVehicle(car, at.x, at.y, at.z + 0.5, heading, true, true)
            or CreateVehicle(car, stop.x, stop.y, stop.z + 0.5, stop.w, true, true) -- no road out of sight: right in front of the bank
        if veh ~= 0 then
            ents[#ents + 1] = veh
            SetEntityAsMissionEntity(veh, true, true)
            SetVehicleOnGroundProperly(veh)
            SetVehicleEngineOn(veh, true, true, false)
            SetVehicleSiren(veh, true)
            for seat = -1, d.perCar - 2 do
                local ped = CreatePedInsideVehicle(veh, 26, model, seat, true, true)
                if ped ~= 0 then
                    ents[#ents + 1] = ped
                    arm(ped)
                    if seat == -1 then drivers[#drivers + 1] = { ped = ped, veh = veh, stop = stop } end
                end
            end
        end
    end
    SetModelAsNoLongerNeeded(car)
    SetModelAsNoLongerNeeded(model)
    local nets = {}
    for i, e in ipairs(ents) do
        local tries = 0
        while not NetworkGetEntityIsNetworked(e) and tries < 40 do NetworkRegisterEntityAsNetworked(e) Wait(25) tries = tries + 1 end
        nets[i] = NetworkGetNetworkIdFromEntity(e)
    end
    Wait(300)
    if #ents == 0 or not Callback.await('sheriffs', d.id, d.wave, nets) then -- the server did not take them: nothing stays behind
        for _, e in ipairs(ents) do if DoesEntityExist(e) then DeleteEntity(e) end end
        return
    end
    for _, t in ipairs(drivers) do
        if DoesEntityExist(t.ped) and DoesEntityExist(t.veh) then
            TaskVehicleDriveToCoordLongrange(t.ped, t.veh, t.stop.x, t.stop.y, t.stop.z, 20.0, 1074528293, 6.0)
        end
    end
end)

-- The nearest of the crew who is on their feet.
local function target(ped)
    local pos, best, near = GetEntityCoords(ped), nil, nil
    for _, src in ipairs(Bank.state.crew) do
        local id = GetPlayerFromServerId(src)
        local p = id ~= -1 and GetPlayerPed(id) or 0
        local d = p ~= 0 and not IsPedDeadOrDying(p, true) and #(GetEntityCoords(p) - pos)
        if d and d < 150.0 and (not near or d < near) then best, near = p, d end
    end
    return best, near
end

local function run(ped, net)
    since[net] = since[net] or GetGameTimer()
    if IsPedInAnyVehicle(ped, false) then
        -- They get out at the bank, or wherever they are stuck after half a minute.
        if #(GetEntityCoords(ped) - Paleto.front) < 32.0 or GetGameTimer() - since[net] > 35000 then TaskLeaveAnyVehicle(ped, 0, 256) end
        return
    end
    if IsPedInCombat(ped, 0) then return end
    local t, near = target(ped)
    if not t then return end
    -- The crew is out of reach inside: come closer first.
    if near > 45.0 then TaskGoToEntity(ped, t, 4000, 20.0, 2.5, 0.0, 0) else TaskCombatPed(ped, t, 0, 16) end
end

CreateThread(function()
    while true do
        Wait(1500)
        local nets = Bank.state and Bank.state.sheriffs
        if nets then
            for _, net in ipairs(nets) do
                local ent = entity(net)
                if ent and IsEntityAPed(ent) and not IsPedDeadOrDying(ent, true) and NetworkHasControlOfEntity(ent) then run(ent, net) end
            end
        elseif next(since) then
            since = {}
        end
    end
end)
