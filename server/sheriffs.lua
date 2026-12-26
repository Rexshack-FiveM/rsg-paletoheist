-- The sheriffs. One player's game makes each wave, because only a game knows the roads; the server decides when, checks what was made,
-- counts who is left and removes them.
local core, int, gap = Heist.core, Heist.int, Heist.gap
local S = Config.Sheriffs
local PED, CAR = joaat(S.model) & 0xFFFFFFFF, joaat(S.car) & 0xFFFFFFFF
local perCar = math.max(1, math.min(2, S.perCar))

function Heist.dismiss(b)
    for _, e in ipairs(b.ents or {}) do if DoesEntityExist(e) then DeleteEntity(e) end end
    b.ents, b.nets, b.alive, b.asked = nil, nil, nil, nil
end

local function alive(b)
    local n = 0
    for _, e in ipairs(b.ents or {}) do if DoesEntityExist(e) and GetEntityType(e) == 1 and GetEntityHealth(e) > 100 then n = n + 1 end end
    return n
end

-- The crew member on their feet nearest to the bank.
local function pick(b, dist)
    local best, near
    for _, src in ipairs(b.srcs) do
        local d = gap(src, Paleto.centre)
        if d < dist and (not near or d < near) and core:IsDead(src) == false and GetPlayerRoutingBucket(src) == 0 then best, near = src, d end
    end
    return best
end

-- Only entities the asked player owns, of the right kind and near the bank are taken.
local function take(src, nets, max)
    if type(nets) ~= 'table' or #nets < 1 or #nets > max then return end
    local ents, list, seen, cars, peds = {}, {}, {}, 0, 0
    for i = 1, #nets do
        local net, ent, tries = int(nets[i], 1, 65535), nil, 0
        if not net or seen[net] then return end
        seen[net] = true
        repeat
            ent = NetworkGetEntityFromNetworkId(net)
            if ent and ent ~= 0 and DoesEntityExist(ent) then break end
            tries = tries + 1
            Wait(100)
        until tries > 30
        if not ent or ent == 0 or not DoesEntityExist(ent) or NetworkGetEntityOwner(ent) ~= src then return end
        local kind, model = GetEntityType(ent), GetEntityModel(ent) & 0xFFFFFFFF
        if kind == 1 and model == PED and not IsPedAPlayer(ent) then peds = peds + 1
        elseif kind == 2 and model == CAR then cars = cars + 1
        else return end
        if GetEntityRoutingBucket(ent) ~= 0 or #(GetEntityCoords(ent) - Paleto.centre) > 400.0 then return end
        ents[i], list[i] = ent, net
    end
    return ents, list, cars, peds
end

Callback.register('sheriffs', function(src, id, wave, nets)
    local b = Heist.bank
    local a = b.asked
    if b.id ~= id or not a or a.src ~= src or a.wave ~= wave or a.busy then return false end
    a.busy = true
    local ents, list, cars, peds = take(src, nets, a.cars * (perCar + 1))
    a.busy = false
    if not ents or cars > a.cars or peds > a.cars * perCar or Heist.bank ~= b or b.asked ~= a then return false end
    b.asked, b.wave = nil, wave
    b.ents, b.nets = b.ents or {}, b.nets or {}
    for i, e in ipairs(ents) do b.ents[#b.ents + 1], b.nets[#b.nets + 1] = e, list[i] end
    b.alive, b.awayAt = alive(b), nil
    Heist.sync()
    return true
end)

function Heist.tickSheriffs(now)
    local b = Heist.bank
    if b.phase == 'idle' then return end
    if b.ents then
        local n = alive(b)
        if n ~= b.alive then
            b.alive = n
            Heist.sync()
        end
        -- The crew got away, or was beaten.
        if pick(b, 200.0) then b.awayAt = nil else b.awayAt = b.awayAt or now end
        if b.phase == 'closed' or b.awayAt and now - b.awayAt > 20 then
            Heist.dismiss(b)
            return Heist.sync()
        end
    end
    if not S.enabled or not b.alarm or b.phase ~= 'held' and b.phase ~= 'vault' then return end
    local a = b.asked
    if a then
        if now - a.at < 40 or a.busy then return end
        b.asked = nil
        a.tries = a.tries + 1
        if a.tries >= 3 then b.wave = a.wave return end -- nobody's game could make them: on to the next wave
    end
    local wave = (b.wave or 0) + 1
    local w = S.waves[wave]
    if not w or now - b.alarmTime < w.after + (b.delay or 0) or (b.alive or 0) + w.cars * perCar > S.maxAlive then return end
    if S.skipWithPolice and #Heist.police() >= S.skipWithPolice then b.wave = wave return end
    local src = pick(b, 100.0)
    if not src then return end
    local cars = math.min(w.cars, #Paleto.stops)
    b.asked = { src = src, wave = wave, cars = cars, at = now, tries = a and a.tries or 0 }
    TriggerClientEvent('rsg-paletoheist:client:sheriffs', src, { id = b.id, wave = wave, cars = cars, perCar = perCar })
end
