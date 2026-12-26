-- The Paleto Bay bank heist. The server owns all of it: the state of the bank, the crew, how far the gate is burned, what is left in the
-- safe, who carries what, and the pay. Clients say what they do and act out what the server says.
local core = exports['rsg-core']
Heist = { bank = nil }       -- shared with server/sheriffs.lua
local runs = {}              -- [src] = a bag: { cid, id, crew, value, till, leftAt, from }
local drops = {}             -- [id] = a bag on the ground: { id, pos, value, heist, crew, till }
local cooldown = {}          -- [citizenid] = time
local nextId, nextDrop = 0, 0

-- phase: 'idle'; 'held' (held up, the gate is shut); 'vault' (the gate is open); 'over' (the safe is locked or empty); 'closed'.
-- crew: { ids = { [citizenid] = true }, size, rep = who got their reputation }. srcs: the crew who are here now, renewed every second.
-- burn: { by, done } in seconds. fill: { [place] = src }. safe: dollars left.
local bank
local function fresh()
    if bank then Heist.dismiss(bank) end
    bank = { phase = 'idle', crew = { ids = {}, size = 0, rep = {} }, srcs = {}, burn = { done = 0 }, fill = {}, safe = Config.SafeMoney }
    Heist.bank = bank
end
Heist.dismiss = function() end -- sheriffs.lua fills this in
fresh()

local blocked, harmless = {}, {}
for _, job in ipairs(Config.BlockedJobs) do blocked[job] = true end
for _, name in ipairs(Config.Harmless) do harmless[name] = true end

local function fail(err, arg) return { ok = false, err = err, arg = arg } end
local function notify(src, key, kind, icon, ...) core:Notify(src, { description = L(key, ...), type = kind, icon = icon or 'lock' }) end
local function flat(a, b) return #(vector2(a.x, a.y) - vector2(b.x, b.y)) end
local function int(v, min, max)
    v = math.tointeger(v)
    return v and v >= min and v <= max and v or nil
end
local function posOf(src)
    local ped = GetPlayerPed(src)
    if ped and ped ~= 0 then return GetEntityCoords(ped), ped end
end
local function gap(src, to)
    local pos = posOf(src)
    return pos and #(pos - to) or math.huge
end
local function jobOf(src)
    local j = core:GetJob(src)
    return j and j.name
end
-- On their feet, not in a vehicle and in the normal world.
local function able(src)
    local _, ped = posOf(src)
    return ped ~= nil and core:IsDead(src) == false and GetPlayerRoutingBucket(src) == 0 and GetVehiclePedIsIn(ped, false) == 0
end
local function inBack(pos) return pos ~= nil and #(pos - Paleto.back.pos) < Paleto.back.radius end
local function inside(pos)
    if not pos then return false end
    if inBack(pos) then return true end
    for _, a in ipairs(Paleto.areas) do
        local dx, dy = a[2].x - a[1].x, a[2].y - a[1].y
        local len = math.sqrt(dx * dx + dy * dy)
        local along = ((pos.x - a[1].x) * dx + (pos.y - a[1].y) * dy) / len
        local side = ((pos.x - a[1].x) * dy - (pos.y - a[1].y) * dx) / len
        if pos.z > a[1].z and pos.z < a[2].z and along >= -1.0 and along <= len + 1.0 and math.abs(side) <= a[3] / 2 + 1.0 then return true end
    end
    return false
end
local function armed(src)
    if GetResourceState('rsg-inventory') ~= 'started' then return false end
    local w = exports['rsg-inventory']:GetCurrentWeapon(src)
    return w ~= nil and not harmless[w.name]
end
local function log(on, event, src, title, level, fields)
    if on then core:Log('paletoheist', event, { src = src, title = title, level = level, fields = fields }) end
end
local function players()
    local list = {}
    for _, id in ipairs(GetPlayers()) do list[#list + 1] = tonumber(id) end
    return list
end
-- The members of a crew who are on the server now.
local function members(crew)
    local list = {}
    for _, src in ipairs(players()) do
        local cid = core:GetCitizenId(src)
        if cid and crew.ids[cid] then list[#list + 1] = src end
    end
    return list
end
local function police()
    local list = {}
    for _, src in ipairs(players()) do if jobOf(src) == Config.Police.job then list[#list + 1] = src end end
    return list
end

-- Officers on duty, for Config.MinPolice. Without rsg-police everybody working the job counts.
local function onDuty()
    if GetResourceState('rsg-police') == 'started' then
        local ok, list = pcall(function() return exports['rsg-police']:GetOfficers() end)
        if ok and type(list) == 'table' then return #list end
    end
    return #police()
end
local function safeLeft() return math.ceil(bank.safe / math.max(1, Config.SafeMoney) * 100) end
local function burned() return math.min(100, math.floor(bank.burn.done / math.max(1, Config.Torch.seconds) * 100)) end
-- A puzzle of rsg-puzzles for a player: its number, or nil when it cannot be used. Its result can be asked once.
local function newPuzzle(src, kind, level)
    if GetResourceState('rsg-puzzles') ~= 'started' then return nil end
    local ok, id = pcall(function() return exports['rsg-puzzles']:Create(src, kind, level) end)
    return ok and id or nil
end
local function puzzleResult(src, id)
    local ok, how = pcall(function() return exports['rsg-puzzles']:Result(src, id) end)
    return ok and how or nil
end
-- Whether the computer behind the counter is of use now: more sheriffs would come, and nobody did it yet.
local function hackable()
    local S = Config.Sheriffs
    return Config.Hack and (bank.phase == 'held' or bank.phase == 'vault') and not bank.hacked and S.enabled and (bank.wave or 0) < #S.waves
        and not (S.skipWithPolice and #police() >= S.skipWithPolice) and GetResourceState('rsg-puzzles') == 'started' or false
end
local function view()
    return { phase = bank.phase, alarm = bank.alarm == true, hack = hackable(), burnBy = bank.burn.by, burn = burned(), safe = safeLeft(), crew = bank.srcs,
        sheriffs = bank.nets, count = bank.alive or 0, left = bank.till and math.max(0, bank.till - os.time()) or nil }
end
local function sync() TriggerClientEvent('rsg-paletoheist:client:bank', -1, view()) end
local function progress()
    local fill = {}
    for i in ipairs(Paleto.fill.places) do if bank.fill[i] then fill[#fill + 1] = bank.fill[i] end end
    local d = { burn = burned(), safe = safeLeft(), fill = fill }
    for _, src in ipairs(bank.srcs) do TriggerClientEvent('rsg-paletoheist:client:progress', src, d) end
end
local function syncRun(src)
    local r = runs[src]
    TriggerClientEvent('rsg-paletoheist:client:run', src, r and { value = r.value, full = r.value >= Config.BagMoney, left = math.max(0, r.till - os.time()) } or nil)
end
-- The bags on the ground that this player may pick up.
local function dropsFor(src)
    local cid, list = core:GetCitizenId(src), {}
    for id, d in pairs(drops) do if cid and d.crew.ids[cid] then list[#list + 1] = { id = id, pos = d.pos, value = d.value } end end
    return list
end
local function syncDrops(crew) for _, src in ipairs(members(crew)) do TriggerClientEvent('rsg-paletoheist:client:drops', src, dropsFor(src)) end end

Heist.core, Heist.int, Heist.gap, Heist.police, Heist.sync = core, int, gap, police, sync

---------------------------------------------------------------- the crew and the start
-- Whether this player can take part. Returns the character, or nil and the answer.
local function allowed(src)
    local cid = core:GetCitizenId(src)
    if not cid or not able(src) then return nil, fail('err_generic') end
    if blocked[jobOf(src) or ''] then return nil, fail('err_job') end
    if bank.crew.ids[cid] then return cid end
    if runs[src] then return nil, fail('err_carrying') end
    if bank.crew.size >= Config.MaxCrew then return nil, fail('err_crew') end
    local wait = (cooldown[cid] or 0) + Config.PlayerCooldown * 60 - os.time()
    if wait > 0 then return nil, fail('err_cooldown', math.ceil(wait / 60)) end
    return cid
end
local function join(src, cid)
    local c = bank.crew
    if c.ids[cid] then return end
    c.ids[cid], c.size = true, c.size + 1
    bank.srcs[#bank.srcs + 1] = src
    cooldown[cid] = os.time()
    notify(src, 'joined', 'info')
end

local testing -- the staff member who used the test command: their next heist needs no police
local function begin(src)
    if bank.phase ~= 'idle' then return fail(bank.phase == 'closed' and 'err_closed' or 'err_generic') end
    local cid, bad = allowed(src)
    if not cid then return bad end
    if testing ~= cid and Config.MinPolice > 0 and onDuty() < Config.MinPolice then return fail('err_police') end
    testing = nil
    nextId = nextId + 1
    local now = os.time()
    bank.id, bank.phase, bank.till, bank.alarmAt, bank.lastNear = nextId, 'held', now + Config.HeistMinutes * 60, now + Config.AlarmSeconds, now
    join(src, cid)
    -- Everybody who stands in the bank with a weapon in hand is in on it.
    for _, other in ipairs(players()) do
        if other ~= src and inside(posOf(other)) and armed(other) then
            local id = allowed(other)
            if id then join(other, id) end
        end
    end
    log(Config.LogStart, 'start', src, 'Paleto Bay bank held up', 'warn', { { name = 'Crew', value = tostring(bank.crew.size) } })
    return { ok = true }
end

-- A weapon held on somebody in the bank, or a shot.
Callback.register('holdup', function(src)
    if bank.phase ~= 'idle' or not inside(posOf(src)) then return fail('err_generic') end
    if not armed(src) then return fail('err_weapon') end
    local res = begin(src)
    if res.ok then sync() end
    return res
end)

-- What the security cameras of rsg-cctv make of the alarm: nil (no cameras, or no rsg-cctv), true (they saw it) or false (they are dark, and
-- the police already got a vague warning instead of this one).
local function cameras(site, people)
    if GetResourceState('rsg-cctv') ~= 'started' then return nil end
    local ok, res = pcall(function() return exports['rsg-cctv']:Alarm(site, people, 'robbery') end)
    if ok then return res end
end
local function alarm()
    if bank.alarm then return end
    bank.alarm, bank.alarmTime = true, os.time()
    if not Config.Police.alert then return end
    if cameras('paleto', bank.srcs) == false then return end
    core:NotifyJob(Config.Police.job, { description = L('police_alert'), type = 'warn', icon = 'shield' })
    if Config.Police.blip then for _, src in ipairs(police()) do TriggerClientEvent('rsg-paletoheist:client:alarm', src) end end
end

---------------------------------------------------------------- the gate and the safe
local function atWork(src) return able(src) and gap(src, Paleto.back.pos) < Paleto.back.radius end
local function placeOf(src) for i in ipairs(Paleto.fill.places) do if bank.fill[i] == src then return i end end end
local function stopWork(src)
    local found = false
    if bank.burn.by == src then bank.burn.by, found = nil, true end
    local i = placeOf(src)
    if i then bank.fill[i], found = nil, true end
    return found
end
local function hasTorch(src)
    return GetResourceState('rsg-inventory') == 'started' and (exports['rsg-inventory']:GetItemCount(src, Config.Torch.name) or 0) > 0
end

Callback.register('burn', function(src)
    if bank.phase ~= 'held' or not atWork(src) then return fail(bank.phase == 'over' and 'err_locked' or 'err_generic') end
    if bank.burn.by and bank.burn.by ~= src then return fail('err_taken') end
    if not hasTorch(src) then return fail('err_no_torch') end
    local cid, bad = allowed(src)
    if not cid then return bad end
    join(src, cid)
    bank.burn.by = src
    sync()
    return { ok = true }
end)

Callback.register('fill', function(src)
    if bank.phase ~= 'vault' or not atWork(src) then return fail(bank.phase == 'over' and 'err_locked' or 'err_generic') end
    local cid, bad = allowed(src)
    if not cid then return bad end
    local r = runs[src]
    if r and r.id ~= bank.id then return fail('err_carrying') end
    if r and r.value >= Config.BagMoney then return fail('err_full') end
    local place = placeOf(src)
    for i in ipairs(Paleto.fill.places) do if not place and not bank.fill[i] then place = i end end
    if not place then return fail('err_taken') end
    join(src, cid)
    bank.fill[place] = src
    return { ok = true, place = place }
end)

Callback.register('stop', function(src)
    if stopWork(src) then sync() end
    return { ok = true }
end)

---------------------------------------------------------------- the computer: a puzzle, and the sheriffs come later when it is solved
local function atComputer(src) return able(src) and gap(src, Paleto.computer) < Config.Reach + 2.0 end
Callback.register('hack', function(src)
    if not hackable() or not atComputer(src) then return fail('err_generic') end
    local cid, bad = allowed(src)
    if not cid then return bad end
    local now, h = GetGameTimer(), bank.hack
    if h and h.by ~= src and now - h.at < 180000 then return fail('err_taken') end
    if bank.hackLock and now < bank.hackLock then return fail('err_hack_locked', math.ceil((bank.hackLock - now) / 1000)) end
    local id = newPuzzle(src, Config.Hack.puzzle, Config.Hack.level)
    if not id then return fail('err_generic') end
    join(src, cid)
    bank.hack = { by = src, id = id, at = now }
    return { ok = true, id = id }
end)
Callback.register('hackDone', function(src)
    local h = bank.hack
    if not h or h.by ~= src then return fail('err_generic') end
    bank.hack = nil
    local how = puzzleResult(src, h.id)
    if how == 'failed' then
        bank.hackLock = GetGameTimer() + Config.Hack.lock * 1000
        return fail('err_hack_locked', Config.Hack.lock)
    end
    if how == 'stopped' then return { ok = true } end
    if how ~= 'solved' or not hackable() or not atComputer(src) then return fail('err_generic') end
    bank.hacked, bank.delay = true, Config.Hack.delay -- read by server/sheriffs.lua
    for _, m in ipairs(bank.srcs) do notify(m, 'hack_done', 'success', 'star', Config.Hack.delay) end
    sync()
    return { ok = true }
end)

---------------------------------------------------------------- bags: knocked out, picked up, handed over
local function lose(src, key)
    local r = runs[src]
    if not r then return end
    runs[src] = nil
    syncRun(src)
    notify(src, key, 'error')
    log(Config.LogLost, 'lost', src, 'Money lost', 'info', { { name = 'Worth', value = '$' .. r.value }, { name = 'Why', value = key } })
end

local function drop(src)
    local r, pos = runs[src], posOf(src)
    if not r then return end
    if not pos or GetPlayerRoutingBucket(src) ~= 0 then return lose(src, 'lost_time') end
    runs[src] = nil
    nextDrop = nextDrop + 1
    drops[nextDrop] = { id = nextDrop, pos = pos, value = r.value, heist = r.id, crew = r.crew, till = r.till }
    syncRun(src)
    for _, m in ipairs(members(r.crew)) do notify(m, m == src and 'dropped_you' or 'dropped', 'warn', 'warn', r.value) end
    syncDrops(r.crew)
end

Callback.register('bag', function(src, id)
    local d, cid = drops[int(id, 1, 1 << 30) or 0], core:GetCitizenId(src)
    if not d or not cid or not d.crew.ids[cid] or not able(src) or gap(src, d.pos) > 4.0 then return fail('err_generic') end
    if blocked[jobOf(src) or ''] then return fail('err_job') end
    local r = runs[src]
    if r and r.id ~= d.heist then return fail('err_carrying') end
    drops[d.id] = nil
    -- One player may carry more than one full bag this way, or nothing could be saved with a full bag of their own.
    if r then r.value, r.till, r.from, r.leftAt = r.value + d.value, math.min(r.till, d.till), d.pos, os.time()
    else runs[src] = { cid = cid, id = d.heist, crew = d.crew, value = d.value, till = d.till, leftAt = os.time(), from = d.pos } end
    syncRun(src)
    syncDrops(d.crew)
    return { ok = true }
end)

local function reputation(src)
    if type(Config.Reputation) ~= 'table' or GetResourceState('rsg-reputation') ~= 'started' then return end
    CreateThread(function()
        for track, points in pairs(Config.Reputation) do
            local ok, err = pcall(function()
                if points > 0 then exports['rsg-reputation']:Add(src, track, points, 'crime_paletoheist')
                elseif points < 0 then exports['rsg-reputation']:Remove(src, track, -points, 'crime_paletoheist') end
            end)
            if not ok then print(('^1[rsg-paletoheist] reputation failed: %s^0'):format(err)) end
        end
    end)
end

-- Everybody of the crew who is on the server gets the same part, wherever they are.
Callback.register('deliver', function(src)
    local r = runs[src]
    if not r or core:IsDead(src) ~= false or GetPlayerRoutingBucket(src) ~= 0 or gap(src, Paleto.meet) > Config.MeetDistance + 2.0 then return fail('err_generic') end
    local took, way = os.time() - r.leftAt, flat(r.from, Paleto.meet)
    if took < way / 70 then
        if GetResourceState('rsg-anticheat') == 'started' then
            exports['rsg-anticheat']:Flag(src, 'paletoheist_delivery', ('%d m in %d s'):format(math.floor(way), took), 4)
        end
        return fail('err_generic')
    end
    runs[src] = nil -- before paying, so nothing is ever paid twice
    local crew, sum = members(r.crew), math.floor(Economy.Price('fare', r.value))
    local share, paid = #crew > 0 and sum // #crew or 0, 0
    if share > 0 then
        for _, m in ipairs(crew) do
            if core:AddMoney(m, Config.PayTo, share, 'crime:paletoheist') then
                paid = paid + 1
                notify(m, 'paid', 'success', 'money', share)
                local cid = core:GetCitizenId(m)
                if cid and not r.crew.rep[cid] then
                    r.crew.rep[cid] = true
                    reputation(m)
                end
            end
        end
    end
    if paid == 0 then
        runs[src] = r
        return fail('err_generic')
    end
    syncRun(src)
    log(Config.LogPaid, 'paid', src, 'Bank money shared', 'success', { { name = 'Bag', value = '$' .. sum }, { name = 'Each', value = '$' .. share }, { name = 'Paid', value = tostring(paid) } })
    return { ok = true }
end)

---------------------------------------------------------------- once a second
local function anybody(test)
    for _, src in ipairs(players()) do if test(posOf(src), src) then return true end end
    return false
end
local function around(dist) return anybody(function(pos, src) return pos and #(pos - Paleto.centre) < dist and core:IsDead(src) == false end) end

local function over(now, key)
    bank.phase, bank.till, bank.overAt = 'over', nil, now
    bank.burn.by, bank.fill = nil, {}
    alarm()
    for _, src in ipairs(bank.srcs) do if gap(src, Paleto.centre) < 60.0 then notify(src, key, 'warn', 'warn') end end
    sync()
end

local function tickBurn(now)
    local b = bank.burn
    if not b.by then return end
    if not atWork(b.by) then b.by = nil return sync() end
    b.done = b.done + 1
    if b.done < Config.Torch.seconds then return progress() end
    local by = b.by
    if not hasTorch(by) or not exports['rsg-inventory']:RemoveItem(by, Config.Torch.name, 1) then
        b.by, b.done = nil, Config.Torch.seconds - 1
        notify(by, 'err_no_torch', 'error')
        return sync()
    end
    b.by, bank.phase = nil, 'vault'
    TriggerClientEvent('rsg-paletoheist:client:kick', by)
    sync()
    for _, src in ipairs(bank.srcs) do notify(src, 'gate_open', 'success') end
end

local function tickFill(now)
    local any = false
    for i in ipairs(Paleto.fill.places) do
        local src = bank.fill[i]
        if src and not atWork(src) then bank.fill[i] = nil
        elseif src then
            any = true
            local r = runs[src]
            local n = math.min(Config.PerSecond, Config.BagMoney - (r and r.value or 0), bank.safe)
            if n > 0 then
                if not r then
                    r = { cid = core:GetCitizenId(src), id = bank.id, crew = bank.crew, value = 0, till = now + Config.EscapeMinutes * 60 }
                    runs[src] = r
                end
                r.value, r.leftAt, r.from, bank.safe = r.value + n, now, Paleto.centre, bank.safe - n
                syncRun(src)
            end
            if n <= 0 or r.value >= Config.BagMoney then
                bank.fill[i] = nil
                if r and r.value >= Config.BagMoney then notify(src, 'bag_full', 'success', 'money') end
            end
        end
    end
    if any then progress() end
    if bank.safe <= 0 then over(now, 'safe_empty') end
end

local function tickBank(now)
    local b = bank
    if b.phase == 'idle' then return end
    b.srcs = members(b.crew)
    if b.phase == 'held' or b.phase == 'vault' then
        if not b.alarm and now >= b.alarmAt then
            alarm()
            sync()
        end
        if b.phase == 'held' then tickBurn(now) else tickFill(now) end
        for _, src in ipairs(b.srcs) do if gap(src, Paleto.centre) < 100.0 and core:IsDead(src) == false then b.lastNear = now end end
        if b.phase ~= 'over' and (now >= b.till or now - b.lastNear > 45) then over(now, 'time_up') end
    elseif b.phase == 'over' then
        if now - b.overAt > 60 and not around(40.0) or now - b.overAt > 600 then
            b.phase, b.alarm = 'closed', nil
            sync()
        end
    elseif now - b.overAt >= Config.BankCooldown * 60 and not anybody(inBack) and (not around(40.0) or now - b.overAt >= (Config.BankCooldown + 10) * 60) then
        fresh()
        sync()
    end
end

local function tickRun(src, r, now)
    if core:GetCitizenId(src) ~= r.cid then return lose(src, 'lost_time') end
    if now >= r.till then return lose(src, 'lost_time') end
    if core:IsDead(src) ~= false then return drop(src) end
    if inside(posOf(src)) then r.leftAt, r.from = now, Paleto.centre end
end

local function guarded(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then print(('^1[rsg-paletoheist] %s^0'):format(tostring(err))) end
end
CreateThread(function()
    while true do
        Wait(1000)
        local now, list = os.time(), {}
        guarded(tickBank, now)
        guarded(Heist.tickSheriffs, now)
        for src in pairs(runs) do list[#list + 1] = src end
        for _, src in ipairs(list) do if runs[src] then guarded(tickRun, src, runs[src], now) end end
        list = {}
        for id, d in pairs(drops) do if now >= d.till then list[#list + 1] = id end end
        for _, id in ipairs(list) do
            local crew = drops[id].crew
            drops[id] = nil
            guarded(syncDrops, crew)
        end
    end
end)

Callback.register('bank', function(src) return { bank = view(), drops = dropsFor(src) } end)

---------------------------------------------------------------- the item
local function ensureItem()
    local inv = exports['rsg-inventory']
    for _ = 1, 60 do
        if GetResourceState('rsg-inventory') == 'started' then
            local ok, items = pcall(function() return inv:Items() end)
            if ok and type(items) == 'table' and next(items) then
                if not items[Config.Torch.name] then
                    local added, err = inv:AddItemDefinition(Config.Torch.name, Config.Torch.item)
                    if not added then print(('^1[rsg-paletoheist] item %s was not added: %s^0'):format(Config.Torch.name, tostring(err))) end
                end
                return
            end
        end
        Wait(1000)
    end
end
CreateThread(ensureItem)
AddEventHandler('onResourceStart', function(res) if res == 'rsg-inventory' then CreateThread(ensureItem) end end)

-- Staff: /paletoheist [open]
if Config.TestCommand then
    RegisterCommand(Config.TestCommand, function(src, args)
        if src == 0 then return print('Use this command in game.') end
        if not IsPlayerAceAllowed(src, Config.Ace) then return notify(src, 'err_access', 'error') end
        local cid = core:GetCitizenId(src)
        if not cid then return end
        fresh()
        cooldown[cid], testing = nil, cid
        if runs[src] then runs[src] = nil syncRun(src) end
        if args[1] == 'open' then
            local res = begin(src)
            if res.ok then bank.phase, bank.burn.done = 'vault', Config.Torch.seconds
            else notify(src, res.err, 'error', nil, res.arg) end
        end
        sync()
        TriggerClientEvent('rsg-paletoheist:client:waypoint', src)
        local open = bank.phase == 'vault'
        notify(src, open and 'test_open' or 'test_ready', 'success', 'info')
        log(Config.LogAdmin, 'admin', src, 'Paleto Bay bank made ready by staff', 'admin', { { name = 'Vault open', value = open and 'Yes' or 'No' } })
    end, false)
end

---------------------------------------------------------------- coming and going
local function gone(src)
    runs[src] = nil
    for i = #bank.srcs, 1, -1 do if bank.srcs[i] == src then table.remove(bank.srcs, i) end end
    if bank.hack and bank.hack.by == src then bank.hack = nil end
    if stopWork(src) then sync() end
end
AddEventHandler('rsg-core:server:playerUnloaded', gone)
AddEventHandler('playerDropped', function() gone(source) end)
AddEventHandler('onResourceStop', function(res) if res == GetCurrentResourceName() then Heist.dismiss(bank) end end)

exports('IsCarrying', function(src) return runs[tonumber(src)] ~= nil end) -- has money from the bank on them
exports('GetState', function() return { phase = bank.phase, alarm = bank.alarm == true } end)
