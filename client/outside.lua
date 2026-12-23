-- Bags on the ground, the meeting point, the map and the police.
local bankBlip, meetBlip, policeBlip
local bags = {}  -- [id] = { obj, blip, pos } what this game shows

local function marker(kind, pos, size, height)
    DrawMarker(kind, pos.x, pos.y, pos.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, size, size, height, 45, 212, 191, 120, false, false, 2, false, nil, nil, false)
end
if Config.BankBlip then
    Config.BankBlip.short = true
    bankBlip = Bank.blip(Paleto.front, Config.BankBlip, 'blip_bank')
end

---------------------------------------------------------------- bags of those who were knocked out
local function hide(id)
    local b = bags[id]
    bags[id] = nil
    Bank.unblip(b.blip)
    if b.obj and DoesEntityExist(b.obj) then DeleteEntity(b.obj) end
end
local function show(d)
    local b = { pos = d.pos, blip = Bank.blip(d.pos, { sprite = 500, colour = 47, scale = 0.7 }, 'blip_bag') }
    bags[d.id] = b
    CreateThread(function()
        local model = Bank.model('prop_cs_heist_bag_02')
        if not model or bags[d.id] ~= b then return end
        b.obj = CreateObject(model, d.pos.x, d.pos.y, d.pos.z - 0.9, false, false, false)
        PlaceObjectOnGroundProperly(b.obj)
        FreezeEntityPosition(b.obj, true)
        SetEntityCollision(b.obj, false, false)
        SetModelAsNoLongerNeeded(model)
    end)
end
CreateThread(function()
    while true do
        local wait, here, gone = 1000, {}, {}
        local pos = GetEntityCoords(PlayerPedId())
        for _, d in ipairs(Bank.drops) do
            here[d.id] = true
            if not bags[d.id] then show(d) end
            local dist = #(pos - d.pos)
            if dist < 40.0 then
                wait = 0
                marker(2, vector3(d.pos.x, d.pos.y, d.pos.z + 0.4), 0.3, 0.3)
                if dist < 2.0 and Bank.free() then
                    Bank.help('prompt_bag')
                    if IsControlJustPressed(0, 38) then
                        CreateThread(function() Bank.doing(function() Bank.call('bag', d.id) end) end)
                        Wait(500)
                        break
                    end
                end
            end
        end
        for id in pairs(bags) do if not here[id] then gone[#gone + 1] = id end end
        for _, id in ipairs(gone) do hide(id) end
        Wait(wait)
    end
end)

---------------------------------------------------------------- the meeting point
CreateThread(function()
    while true do
        local wait = 1000
        local want = Bank.run and not Bank.inside and Paleto.meet or nil
        if want and not meetBlip then
            meetBlip = Bank.blip(want, { sprite = 500, colour = 47, scale = 0.9 }, 'blip_meet')
            SetBlipRoute(meetBlip, true)
            SetBlipRouteColour(meetBlip, 47)
        elseif not want and meetBlip then
            Bank.unblip(meetBlip)
            meetBlip = nil
        end
        if want and not Bank.dead() then
            local dist = #(GetEntityCoords(PlayerPedId()) - want)
            if dist < 60.0 then
                wait = 0
                marker(1, vector3(want.x, want.y, want.z - 1.0), 5.0, 1.0)
                if dist < Config.MeetDistance and not Bank.busy and not IsNuiFocused() then
                    Bank.help('prompt_deliver')
                    if IsControlJustPressed(0, 38) then
                        CreateThread(function() Bank.doing(function() Bank.call('deliver') end) end)
                        Wait(500)
                    end
                end
            end
        end
        Wait(wait)
    end
end)

---------------------------------------------------------------- the police, and staff
RegisterNetEvent('rsg-paletoheist:client:alarm', function()
    local cfg = Config.Police.blip
    if not cfg then return end
    Bank.unblip(policeBlip)
    local b = Bank.blip(Paleto.front, cfg, 'blip_alarm')
    policeBlip = b
    SetTimeout(cfg.seconds * 1000, function() if policeBlip == b then Bank.unblip(b) policeBlip = nil end end)
end)
RegisterNetEvent('rsg-paletoheist:client:waypoint', function() SetNewWaypoint(Paleto.front.x, Paleto.front.y) end)

-- Back at the character screen.
AddEventHandler('rsg-core:client:dataChanged', function(data)
    if data then return end
    Bank.unblip(policeBlip)
    policeBlip = nil
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    local list = {}
    for id in pairs(bags) do list[#list + 1] = id end
    for _, id in ipairs(list) do hide(id) end
    Bank.unblip(bankBlip)
    Bank.unblip(meetBlip)
    Bank.unblip(policeBlip)
end)
