-- What the other files share: messages, streaming, the panel, and the state the server sends. The server decides everything that matters.
Bank = { state = nil, run = nil, drops = {}, near = false, inside = false, busy = false } -- state: as the server sees it; run: this player's bag
local panelOn, ready = false, false
local QUIET = { idle = true, closed = true }

function Bank.notify(key, kind, ...) exports['rsg-core']:Notify({ description = L(key, ...), type = kind, icon = 'lock' }) end

function Bank.help(key)
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(L(key))
    EndTextCommandDisplayHelp(0, false, true, -1)
end

-- Calls the server and shows what went wrong. Returns the answer, or nil.
function Bank.call(name, ...)
    local res = Callback.await(name, ...)
    if res and res.ok then return res end
    if res and res.arg then Bank.notify(res.err, 'error', res.arg) else Bank.notify(res and res.err or 'err_generic', 'error') end
end

local function load(request, loaded, name, ms)
    local limit = GetGameTimer() + ms
    request(name)
    while not loaded(name) and GetGameTimer() < limit do Wait(10) end
    return loaded(name)
end
function Bank.model(name)
    local hash = joaat(name)
    return IsModelInCdimage(hash) and load(RequestModel, HasModelLoaded, hash, 8000) and hash or nil
end
function Bank.dict(name) return load(RequestAnimDict, HasAnimDictLoaded, name, 5000) end
function Bank.ptfx(name) return load(RequestNamedPtfxAsset, HasNamedPtfxAssetLoaded, name, 4000) end

function Bank.dead() return IsEntityDead(PlayerPedId()) end
function Bank.free() return not Bank.busy and not Bank.dead() and not IsPedInAnyVehicle(PlayerPedId(), false) and not IsNuiFocused() end
function Bank.phase() return Bank.state and Bank.state.phase end
function Bank.isCrew(id)
    for _, src in ipairs(Bank.state and Bank.state.crew or {}) do if src == id then return true end end
    return false
end
function Bank.mine() return Bank.isCrew(GetPlayerServerId(PlayerId())) end

-- Runs fn while nothing else can be done, and never leaves the player stuck when it fails.
function Bank.doing(fn, ...)
    if Bank.busy or Bank.dead() then return end
    Bank.busy = true
    local ok, err = pcall(fn, ...)
    Bank.busy = false
    if not ok then print(('^1[rsg-paletoheist] %s^0'):format(tostring(err))) end
end

function Bank.blip(pos, cfg, key)
    local b = AddBlipForCoord(pos.x, pos.y, pos.z)
    SetBlipSprite(b, cfg.sprite)
    SetBlipColour(b, cfg.colour)
    SetBlipScale(b, cfg.scale)
    SetBlipAsShortRange(b, cfg.short == true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(L(key))
    EndTextCommandSetBlipName(b)
    return b
end
function Bank.unblip(b) if b and DoesBlipExist(b) then RemoveBlip(b) end end

function Bank.atBack(pos) return #(pos - Paleto.back.pos) < Paleto.back.radius end
-- Inside the bank, the same shape as on the server.
function Bank.indoors(pos)
    if Bank.atBack(pos) then return true end
    for _, a in ipairs(Paleto.areas) do
        local dx, dy = a[2].x - a[1].x, a[2].y - a[1].y
        local len = math.sqrt(dx * dx + dy * dy)
        local along = ((pos.x - a[1].x) * dx + (pos.y - a[1].y) * dy) / len
        if pos.z > a[1].z and pos.z < a[2].z and along >= 0.0 and along <= len
            and math.abs((pos.x - a[1].x) * dy - (pos.y - a[1].y) * dx) / len <= a[3] / 2 then return true end
    end
    return false
end

---------------------------------------------------------------- panel
-- Seconds left, between two messages of the server.
local function left(d) return d and d.left and math.max(0, math.ceil(d.left - (GetGameTimer() - d.at) / 1000)) end
local function clock(s) return ('%d:%02d'):format(s // 60, s % 60) end

function Bank.panel()
    local s, r = Bank.state, Bank.run
    local here = s and not QUIET[s.phase] and Bank.near and (Bank.inside or Bank.mine())
    if IsPauseMenuActive() or not here and not r then
        if panelOn then SendNUIMessage({ action = 'hide' }) panelOn = false end
        return
    end
    panelOn = true
    local d = { action = 'panel', position = Config.PanelPosition, title = L('panel_title'), rows = {}, bars = {}, hints = {} }
    local rows = d.rows
    if here then
        d.warn = s.phase == 'over'
        d.status = L(s.phase == 'over' and 'stage_over' or s.phase == 'vault' and 'stage_vault' or 'stage_gate')
        if s.phase == 'held' then d.bars[1] = { L('panel_gate'), s.burn } elseif s.phase == 'vault' then d.bars[1] = { L('panel_safe'), s.safe } end
        local t = left(s)
        if t then rows[#rows + 1] = { L('panel_time'), clock(t) } end
        if s.count > 0 then rows[#rows + 1] = { L('panel_sheriffs'), tostring(s.count) } end
        if Config.Police.alert or Config.Sheriffs.enabled then rows[#rows + 1] = { L('panel_alarm'), L(s.alarm and 'alarm_on' or 'alarm_off') } end
    else
        d.status = L('stage_run')
        rows[1] = { L('panel_time'), clock(left(r)) }
    end
    if r then rows[#rows + 1] = { L('panel_bag'), '$' .. r.value } end
    if Bank.working then d.hints[1] = { 'X', L('hint_stop') } end
    SendNUIMessage(d)
end

CreateThread(function()
    while true do
        Wait(400)
        if panelOn or Bank.near or Bank.run then Bank.panel() end
    end
end)

---------------------------------------------------------------- from the server
local function set(s)
    s.at = GetGameTimer()
    Bank.state = s
    Bank.panel()
end
RegisterNetEvent('rsg-paletoheist:client:bank', set)
RegisterNetEvent('rsg-paletoheist:client:progress', function(d)
    if Bank.state then Bank.state.burn, Bank.state.safe, Bank.state.fill = d.burn, d.safe, d.fill end
end)
RegisterNetEvent('rsg-paletoheist:client:run', function(r)
    if r then r.at = GetGameTimer() end
    Bank.run = r
    Bank.panel()
end)
RegisterNetEvent('rsg-paletoheist:client:drops', function(list) Bank.drops = list end)
-- Asks for the state of the bank, and for the bags on the ground that are this character's business.
local function fetch()
    ready = false
    while not ready do
        local s = Callback.await('bank')
        if s then
            Bank.drops = s.drops
            set(s.bank)
            ready = true
        else
            Wait(5000)
        end
    end
end
CreateThread(fetch)

-- Back at the character screen, or a new character.
local playing = false
AddEventHandler('rsg-core:client:dataChanged', function(data)
    if data then
        if not playing then playing = true if ready then CreateThread(fetch) end end
        return
    end
    playing = false
    Bank.run, Bank.drops = nil, {}
    Bank.panel()
end)
