-- PV BOT (TEST) | their PVFINDER V3 scanner, reporting to OUR radar (relay.worst.homes, KINZARO)
-- Kept from their script: the egg scanner (catalog, zones, Halloween eggs, earnings / kg), light mode, the teleport.
-- Replaced: everything that talked to their services (pvfinder.onrender.com, bots-pro.onrender.com/control,
-- cz-radar-bot.onrender.com/api/detections). It now uses our relay's bot routes:
--   /pv/bot/register  sign up (token kept in a file, same file as our own bot script)
--   /pv/hop/start     "I arrived in this server"       (counts the hop on the dashboard Bots tab)
--   /pv/report        the eggs of this server, the WHOLE list (so the radar can tell when an egg is robbed)
--   /pv/hop/next      where to go: stay (no hunt) / a server / fetch Roblox's server list page / wait
--   /pv/hop/release   a teleport that failed, with Roblox's reason (shown on the Bots tab)
-- Options (before the loadstring):  getgenv().Kinzaro_BOT_HOP = false  stay in one server
--                                   getgenv().Kinzaro_BOT_LIGHT = false keep drawing the game
--                                   (the old PV_BOT_HOP / PV_BOT_LIGHT names still work)

local RS = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")
local RunService = game:GetService("RunService")

local RELAY = "https://relay.worst.homes"   -- bare /pv/* = the KINZARO radar (Impact and PV copy its eggs)
local SELF_URL = "https://raw.githubusercontent.com/AsaiyaSCRIPTS/PV-Bots/refs/heads/main/Test-Bot.lua"
local SCAN_EVERY = 1      -- seconds between reads of the game's egg data
local REPORT_EVERY = 20   -- send the list again after this long even when nothing changed
local EMPTY_WAIT = 10     -- after joining, an EMPTY list is only sent once this many seconds passed (eggs still loading)

local ENV = (type(getgenv) == "function" and getgenv()) or _G
if ENV.PV_TESTBOT_RUNNING then return end
ENV.PV_TESTBOT_RUNNING = true
local running = true

local AREAS = {
    cherryblossom = "Cherry Blossom",
    lightdark = "Light Dark",
    angelsdemons = "Light Dark",
    titantemple = "Titan Temple",
    enchantedforest = "Enchanted Forest",
    tundra = "Tundra",
    tundrabiome = "Tundra",
    tundraworld = "Tundra",
    tundrazone = "Tundra",
    nutcrackerkingdom = "Nutcracker Kingdom",
    nutcracker = "Nutcracker Kingdom",
    candycaneforest = "Candycane Forest",
    candycane = "Candycane Forest",
    christmasvillage = "Christmas Village",
    alien = "Alien",
    alienbiome = "Alien",
    alienworld = "Alien",
    alienplanet = "Alien",
    alienplanetbiome = "Alien",
    alienlagoon = "Alien Lagoon"
}

local function allRarity(asset)
    local r = type(asset) == "table" and asset.Rarity or nil
    if type(r) == "table" then
        return tostring(r.DisplayName or r._id or "Unknown")
    elseif type(r) == "string" then
        return r
    end
    return "Unknown"
end

local function norm(x)
    return tostring(x or ""):lower():gsub("[^%w]", "")
end

local function resolveZone(areaId)
    local key = norm(areaId)
    if AREAS[key] then return AREAS[key] end
    if key:find("nutcracker", 1, true) then return "Nutcracker Kingdom" end
    if key:find("candycane", 1, true) then return "Candycane Forest" end
    if key:find("christmasvillage", 1, true) then return "Christmas Village" end
    if key:find("tundra", 1, true) then return "Tundra" end
    if key:find("alien", 1, true) then return "Alien" end
    -- ours: any other area id made readable ("FrozenPeaksBiome" -> "Frozen Peaks"), so a new biome still reports
    if type(areaId) == "string" and areaId ~= "" then
        local t = areaId:gsub("[_%s]*[Bb]iome$", ""):gsub("[_%s]*[Zz]one$", ""):gsub("[_%s]*[Ww]orld$", "")
        t = t:gsub("[_%-]+", " "):gsub("(%l)(%u)", "%1 %2"):match("^%s*(.-)%s*$")
        if t ~= "" then return t:sub(1, 40) end
    end
    return nil
end

local function module(path)
    local node = RS
    for _, part in ipairs(path) do
        node = node:FindFirstChild(part)
        if not node then return nil end
    end
    if not node:IsA("ModuleScript") then return nil end
    local ok, value = pcall(require, node)
    return ok and value or nil
end

if not game:IsLoaded() then game.Loaded:Wait() end
do   -- the game's modules can take a moment to replicate
    local t0 = os.clock()
    while os.clock() - t0 < 30 and not (RS:FindFirstChild("Client") and RS:FindFirstChild("Data")) do task.wait(0.5) end
end

local EggState = module({"Client", "EggState"})
local Assets = module({"Data", "Assets"})
local Mutations = module({"Shared", "Modules", "Mutations"})
local EggRecords = module({"Shared", "Util", "EggRecords"})
local HalloweenPets = module({"Data", "HalloweenPets"})

local DIR = type(Assets) == "table"
    and type(Assets.Directory) == "table"
    and Assets.Directory or {}

local SPECS = type(HalloweenPets) == "table"
    and type(HalloweenPets.Specs) == "table"
    and HalloweenPets.Specs or {}

-- CATALOG

local index = {}

local function addAlias(name, asset, id)
    local k = norm(name)
    if k == "" or type(asset) ~= "table" then return end
    local old = index[k]
    if old == nil then
        index[k] = { asset = asset, id = tostring(id) }
    elseif old ~= false and old.id ~= tostring(id) then
        index[k] = false
    end
end

for id, data in pairs(DIR) do
    if type(data) == "table" then
        addAlias(id, data, id)
        addAlias(data.DisplayName, data, id)
    end
end

for key, spec in pairs(SPECS) do
    if type(spec) == "table" then
        local id = tostring(spec.Id or key)
        local data = DIR[id] or DIR[key]
        if type(data) == "table" then
            addAlias(id, data, id)
            addAlias(key, data, id)
            addAlias(spec.EggSource, data, id)
            addAlias(spec.EggModel, data, id)
        end
    end
end

local function findAsset(source)
    local k = norm(source)
    if k == "" or k == "halloweenegg" then return nil end
    local match = index[k]
    if type(match) == "table" then return match.asset, match.id end
    local direct = DIR[tostring(source)]
    if type(direct) == "table" then return direct, tostring(source) end
    return nil
end

local function rarity(asset)
    return allRarity(asset)
end

local function scaleFactor(scale)
    if scale > 5 then
        return (scale / 5)^1.2 * 19.637875755794113
    end
    return scale^1.85
end

local function earnings(asset, scale, muts)
    local base = type(asset) == "table" and tonumber(asset.EarningRate) or nil
    if not base then return nil end
    local mult = 1
    if type(muts) == "table" and type(Mutations) == "table" and type(Mutations.EarningsFor) == "function" then
        local ok, value = pcall(Mutations.EarningsFor, muts)
        if ok and type(value) == "number" and value > 0 then mult = value end
    end
    return base * scaleFactor(scale) * mult
end

local function weight(id, scale)
    if type(EggRecords) == "table" and type(EggRecords.WeightKgForScale) == "function" then
        local ok, n = pcall(EggRecords.WeightKgForScale, id, scale)
        if ok then return tonumber(n) end
    end
    return nil
end

local function mutationNames(muts)
    if type(muts) ~= "table" then return "" end
    local a = {}
    for k, v in pairs(muts) do
        if v == true then
            table.insert(a, tostring(k))
        elseif type(v) == "string" then
            table.insert(a, v)
        end
    end
    table.sort(a)
    return table.concat(a, ", ")
end

local function getScale(model)
    if model:IsA("Model") then
        local ok, n = pcall(function() return model:GetScale() end)
        if ok and type(n) == "number" then return n end
    end
    return nil
end

local function halloweenZone(obj)
    local attr = obj:GetAttribute("Zone")
    if attr ~= nil then return tostring(attr) end
    local dimension = workspace:FindFirstChild("HalloweenDimension")
    local zones = dimension and dimension:FindFirstChild("Zones")
    if zones then
        local ok, pos = pcall(function()
            return obj:IsA("Model") and obj:GetPivot().Position or obj.Position
        end)
        if ok and typeof(pos) == "Vector3" then
            for i = 3, 1, -1 do
                local part = zones:FindFirstChild("Zone" .. i)
                if part and part:IsA("BasePart") then
                    local p = part.CFrame:PointToObjectSpace(pos)
                    if math.abs(p.X) <= part.Size.X / 2 and math.abs(p.Z) <= part.Size.Z / 2 then
                        return tostring(i)
                    end
                end
            end
        end
    end
    return "?"
end

local knownNames = {}
local localEggIDs = setmetatable({}, {__mode = "k"})

local RADAR_CATALOG = {
    ["gorilla king"]=true, ["nightflame"]=true, ["cosmic dragon"]=true, ["cosmic skeleton boss"]=true,
    ["gorillastein"]=true, ["abomination kong"]=true, ["alien skeleton boss"]=true, ["archangel"]=true,
    ["cave dragon"]=true, ["celestial sunlion"]=true, ["centaur"]=true, ["eternal lunar dragon"]=true,
    ["gargoyle"]=true, ["godzilla"]=true, ["jellyfish"]=true, ["king kong"]=true, ["kitsune"]=true,
    ["medusa"]=true, ["mosasaurus"]=true, ["oni tiger"]=true, ["pegasus"]=true, ["pure jellyfish"]=true,
    ["razorfang"]=true, ["royal skywhale"]=true, ["shark"]=true, ["shelltide voyager"]=true,
    ["skeleton horse"]=true, ["stag"]=true, ["starry fox"]=true, ["unicorn"]=true, ["voidseer pumpkin"]=true,
    ["werewolf"]=true, ["world burner"]=true, ["razorg"]=true, ["canefang"]=true, ["nutcracker conductor"]=true,
    ["mutant shark"]=true,
}

local function catalogKey(value)
    return tostring(value or ""):match("^%s*(.-)%s*$"):lower()
end

local TUNDRA_PETS = {
    flurryhare=true, frostwingowl=true, tundraox=true, glacierwalrus=true,
    glacierelk=true, glacierhornrhino=true, frostbite=true, theabominable=true
}
local ALIEN_PETS = {
    bloomfin=true, vexlet=true, bloomspire=true, glacigon=true, redmaw=true,
    aurorastag=true, viridianprowler=true, obsidianrex=true, jellynova=true,
    flarefish=true, tideler=true, abyssjaw=true, prismare=true, nebulothkraken=true
}
local function resolvePetZone(name)
    local key = norm(name)
    if TUNDRA_PETS[key] then return "Tundra" end
    if ALIEN_PETS[key] then return "Alien" end
    return nil
end

-- Secret / Eternal / Divine anywhere, plus their named list. The relay drops lower tiers and applies the
-- dashboard's Eggs tab (on / send / hop) itself.
local TOP = { secret = true, eternal = true, divine = true }
local function catalogIncludes(name, zone, asset)
    if TOP[catalogKey(rarity(asset))] then return type(asset) == "table" end
    return RADAR_CATALOG[catalogKey(name)] == true
end

-- every egg on the map here that the radar wants. Returns rows, scopes (the sources that could be read)
local function collect()
    local rows, scopes = {}, {}
    local seen = {}

    if type(EggState) == "table" and type(EggState.ReadFieldEggs) == "function" then
        local ok, snap = pcall(EggState.ReadFieldEggs)
        if ok and type(snap) == "table" and type(snap.Records) == "table" then
            table.insert(scopes, "G")
            for key, rec in pairs(snap.Records) do
                if type(rec) == "table" then
                    local state = tostring(rec.State or "?")
                    local uid = tostring(rec.Uid or key)
                    if (state == "Slot" or state == "Dropped") and not seen["G/" .. uid] then
                        seen["G/" .. uid] = true
                        local asset, id = findAsset(rec.AssetCategory)
                        local displayName = tostring((asset and (asset.DisplayName or id)) or rec.AssetCategory or "Egg")
                        local zone = resolveZone(rec.AreaId) or resolvePetZone(displayName)
                        if catalogIncludes(displayName, zone, asset) then
                            local scale = tonumber(rec.AssetScale) or 1
                            local muts = type(rec.Mutations) == "table" and rec.Mutations or {}
                            table.insert(rows, {
                                u = "G/" .. uid, n = displayName, t = rarity(asset), z = zone or "",
                                v = asset and earnings(asset, scale, muts) or nil,
                                k = asset and weight(id, scale) or nil,
                                s = scale, m = mutationNames(muts),
                                b = asset and tonumber(asset.EarningRate) or nil,
                                st = state,   -- "Slot" (spawned this wave) or "Dropped" (lying on the ground, can be an old wave's egg)
                            })
                        end
                    end
                end
            end
        end
    end

    -- HALLOWEEN (only while that event's world exists)
    local dim = workspace:FindFirstChild("HalloweenDimension")
    local eggs = dim and dim:FindFirstChild("WorldEggs")
    if eggs then
        table.insert(scopes, "H")
        for _, obj in ipairs(eggs:GetChildren()) do
            local rawUid = obj:GetAttribute("HalloweenEggUid")
            if not rawUid then
                if not localEggIDs[obj] then localEggIDs[obj] = "local-" .. HttpService:GenerateGUID(false) end
                rawUid = localEggIDs[obj]
            end
            local uid = tostring(rawUid)
            local source = obj:GetAttribute("PreparedSourceName")
            if source and tostring(source) ~= "" then knownNames[uid] = tostring(source) else source = knownNames[uid] end
            if source and norm(source) ~= "halloweenegg" then
                local asset = findAsset(source)
                local displayName = tostring((asset and asset.DisplayName) or source)
                if catalogIncludes(displayName, nil, asset) and not seen["H/" .. uid] then
                    seen["H/" .. uid] = true
                    local scale = getScale(obj) or 1
                    table.insert(rows, {
                        u = "H/" .. uid, n = displayName, t = rarity(asset), z = "Halloween Z" .. halloweenZone(obj),
                        v = asset and earnings(asset, scale, nil) or nil, k = nil, s = scale, m = "",
                        b = asset and tonumber(asset.EarningRate) or nil,
                    })
                end
            end
        end
    end
    return rows, scopes
end

-- ================================================================== talking to OUR relay
local player = Players.LocalPlayer
if not player then warn("[PV TEST BOT] no LocalPlayer") return end
local PLACE, JOB = tostring(game.PlaceId), tostring(game.JobId or "")
local function status(message)
    ENV.PV_TESTBOT_STATUS = tostring(message)
    print("[PV TEST BOT] " .. tostring(message))
end
local REQUEST = (type(request) == "function" and request) or (type(http_request) == "function" and http_request)
    or (type(syn) == "table" and type(syn.request) == "function" and syn.request)
    or (type(http) == "table" and type(http.request) == "function" and http.request) or nil
if not REQUEST then status("this executor can't make web requests") return end
if PLACE == "0" or JOB == "" then status("no PlaceId / JobId") return end

local function call(method, url, data, auth)
    local headers = { ["Accept"] = "application/json" }
    local opt = { Url = url, Method = method, Headers = headers, Timeout = 20 }
    if data ~= nil then headers["Content-Type"] = "application/json"; opt.Body = HttpService:JSONEncode(data) end
    if auth and auth ~= "" then headers.Authorization = "Bearer " .. auth end
    local ok, res = pcall(REQUEST, opt)
    if not ok or type(res) ~= "table" then return 0, nil end
    local code = tonumber(res.StatusCode or res.Status or res.status_code or res.status) or 0
    local okJ, parsed = pcall(function() return HttpService:JSONDecode(tostring(res.Body or res.body or "{}")) end)
    return code, okJ and type(parsed) == "table" and parsed or nil
end

-- sign up: the same token file as our own bot script, so an account keeps one place on the Bots tab
local TOKEN_FILE = "PVFinder_bot_" .. tostring(player.UserId) .. ".txt"
local token = ""
local function getToken(fresh)
    if not fresh then
        if type(ENV.PV_BOT_TOKEN) == "string" and ENV.PV_BOT_TOKEN ~= "" then return ENV.PV_BOT_TOKEN end
        local ok, t = pcall(function() if isfile and readfile and isfile(TOKEN_FILE) then return readfile(TOKEN_FILE) end end)
        if ok and type(t) == "string" and t:match("^pvb_[%w_%-]+$") then ENV.PV_BOT_TOKEN = t; return t end
    end
    for i = 1, 5 do
        local code, d = call("POST", RELAY .. "/pv/bot/register", { uid = tostring(player.UserId), name = player.Name })
        if (code == 201 or code == 200) and d and type(d.token) == "string" then
            ENV.PV_BOT_TOKEN = d.token
            pcall(function() if writefile then writefile(TOKEN_FILE, d.token) end end)
            status("signed up with the radar")
            return d.token
        end
        status("sign up failed (HTTP " .. tostring(code) .. "), retrying")
        task.wait(math.min(5 * i, 20))
    end
    return nil
end
local function api(path, data)
    token = getToken(false) or ""
    if token == "" then return 0, nil end
    local code, d = call("POST", RELAY .. path, data, token)
    if code == 401 then   -- the relay forgot this bot (removed after 5 days away): sign up again once
        ENV.PV_BOT_TOKEN = nil
        token = getToken(true) or ""
        if token ~= "" then code, d = call("POST", RELAY .. path, data, token) end
    end
    return code, d
end

-- the eggs of this server -> /pv/report. The whole list every time: an egg the radar had that is missing from it
-- was robbed. ROBBED DOUBLE-CHECK (ours): an egg missing from a look is only left out once it was missing in 3 looks
-- over at least 5 seconds, so a quick state change never shows as Robbed.
local sent, missing = {}, {}
local function build(rows)
    local now, list = {}, {}
    for _, r in ipairs(rows) do now[r.u] = r; missing[r.u] = nil end
    for u, r in pairs(sent) do
        if not now[u] then
            local m = missing[u]
            if not m then m = { first = os.clock(), n = 0 }; missing[u] = m end
            m.n = m.n + 1
            if m.n >= 3 and os.clock() - m.first >= 5 then missing[u] = nil else now[u] = r end
        end
    end
    for _, r in pairs(now) do
        local v = tonumber(r.v)
        if v and (v < 0 or v ~= v or v == math.huge or v >= 1e18) then v = nil end
        list[#list + 1] = { u = r.u, n = r.n, t = r.t, v = v or 0, k = r.k, s = r.s, m = r.m, z = r.z, b = r.b, st = r.st }
    end
    table.sort(list, function(a, b) return a.u < b.u end)
    return list
end
-- VIP HOLD (Dec 21, 2026): the relay sends the Roblox names to watch for (its answer to /pv/report). While the radar
-- holds this server's big egg for a VIP, this bot stays (hop/next says stay) and tells the relay as soon as one of
-- those names is in the server (vip = true): then the egg is never shown to anyone else.
local WATCH = {}
local function vipHere()
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= player and WATCH[string.lower(p.Name)] then return true end
    end
    return false
end
local vipKick = false
Players.PlayerAdded:Connect(function(p) if WATCH[string.lower(p.Name)] then vipKick = true end end)
local function post(list)
    local code, d = call("POST", RELAY .. "/pv/report", {
        uid = tostring(player.UserId), name = player.Name, placeId = PLACE, jobId = JOB, eggs = list, players = #Players:GetPlayers(),
        vip = vipHere(),
    })
    if code == 200 then sent = {}; for _, e in ipairs(list) do sent[e.u] = e end end
    if type(d) == "table" and type(d.watch) == "table" then
        local w = {}
        for _, n in ipairs(d.watch) do if type(n) == "string" then w[string.lower(n)] = true end end
        WATCH = w
    end
    return code
end

-- light mode (bots): only how this client draws, nothing in the game changes
local renderOff = false
if ENV.PV_BOT_LIGHT ~= false then
    pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end)
    renderOff = pcall(function() RunService:Set3dRenderingEnabled(false) end)
end
ENV.PV_TESTBOT_STOP = function()
    running = false
    ENV.PV_TESTBOT_RUNNING = nil
    if renderOff then pcall(function() RunService:Set3dRenderingEnabled(true) end) end
end

-- ================================================================== scanner: reports this server the whole time it is here
local reportedOnce = false
task.spawn(function()
    local joinedAt, seenAny, lastSig, lastSent = os.clock(), false, nil, -math.huge
    while running do
        local ok, rows, scopes = pcall(collect)
        if ok and type(rows) == "table" and type(scopes) == "table" and #scopes > 0 then
            if #rows > 0 then seenAny = true end
            if seenAny or os.clock() - joinedAt >= EMPTY_WAIT then
                local list = build(rows)
                local ids = {}
                for _, e in ipairs(list) do ids[#ids + 1] = e.u end
                local sig = table.concat(ids, "|") .. (vipHere() and "|vip" or "")
                if sig ~= lastSig or vipKick or os.clock() - lastSent >= REPORT_EVERY then
                    vipKick = false
                    local code = post(list)
                    if code == 200 then
                        lastSig, lastSent, reportedOnce = sig, os.clock(), true
                        if #list > 0 then status(("reported %d egg(s)"):format(#list)) end
                    elseif code ~= 429 then
                        lastSent = os.clock() - REPORT_EVERY + 3   -- relay unreachable: try again in a few seconds
                    end
                end
            end
        end
        task.wait(SCAN_EVERY)
    end
end)

-- ================================================================== hopping (the relay decides: our hunts, our server list)
local function queueSelf()
    local q = (type(queue_on_teleport) == "function" and queue_on_teleport)
        or (type(queueonteleport) == "function" and queueonteleport)
        or (type(syn) == "table" and type(syn.queue_on_teleport) == "function" and syn.queue_on_teleport)
    if not q then status("this executor has no queue_on_teleport: turn on auto-execute so the bot keeps going") return end
    pcall(q, ([=[
local e = getgenv and getgenv() or _G
e.PV_BOT = true
e.PV_BOT_HOP = %s
e.PV_BOT_LIGHT = %s
e.PV_TESTBOT_RUNNING = nil
for attempt = 1, 6 do
    local ok, src = pcall(function() return game:HttpGet("%s") end)
    if ok and type(src) == "string" then
        local f = loadstring(src)
        if f then f() return end
    end
    task.wait(math.min(5 * attempt, 20) + math.random(1, 4))
end
warn("[PV TEST BOT] could not download the script after 6 tries")
]=]):format(tostring(ENV.PV_BOT_HOP ~= false), tostring(ENV.PV_BOT_LIGHT ~= false), SELF_URL))
end

-- one page of Roblox's public server list (the page the relay asked for)
local function serverPage(cursor)
    local url = "https://games.roblox.com/v1/games/" .. PLACE .. "/servers/Public?sortOrder=Asc&limit=100"
    if cursor and cursor ~= "" then
        url = url .. "&cursor=" .. tostring(cursor):gsub("([^%w%-_%.~])", function(c) return string.format("%%%02X", string.byte(c)) end)
    end
    local code, data = call("GET", url, nil, nil)
    if code ~= 200 or not data or type(data.data) ~= "table" then return { cursor = cursor, error = code } end
    local list = {}
    for _, item in ipairs(data.data) do
        if type(item) == "table" and type(item.id) == "string" and item.id ~= JOB then
            list[#list + 1] = { id = item.id, playing = tonumber(item.playing) or 0, max = tonumber(item.maxPlayers) or 0 }
        end
    end
    return { cursor = cursor, next = data.nextPageCursor or "", servers = list }
end

-- true = the teleport is happening (this script ends with this server)
local function teleportTo(job)
    queueSelf()
    local failed, result, msg = false, nil, nil
    local conn = TeleportService.TeleportInitFailed:Connect(function(plr, r, m)
        if plr == player then failed, result, msg = true, r, m end
    end)
    local ok, err = pcall(function() TeleportService:TeleportToPlaceInstance(tonumber(PLACE), job, player) end)
    if not ok then failed, msg = true, tostring(err) end
    status("teleport requested to " .. job)
    local timeout = os.clock() + 35
    while running and not failed and game.JobId == JOB and os.clock() < timeout do task.wait(0.1) end
    if conn then conn:Disconnect() end
    if game.JobId ~= JOB then return true end
    -- still here: tell the relay why (the dashboard Bots tab shows it) and give the server back
    local why = result and tostring(result):gsub("^Enum%.TeleportResult%.", "") or (failed and "error" or "timeout")
    if msg and msg ~= "" then why = why .. ": " .. tostring(msg):sub(1, 60) end
    api("/pv/hop/release", { jobId = job, failed = true, full = result == Enum.TeleportResult.GameFull, why = why })
    status("could not join (" .. why .. ")")
    if result == Enum.TeleportResult.Flooded or tostring(msg or ""):lower():find("flood", 1, true) then
        local w = 60 + math.random(5, 20)
        status(("Roblox says too many teleports: waiting %ds"):format(w))
        task.wait(w)
    end
    return false
end

-- Dec 25: BUTTERFLY BLOOM. The game fires RE/LiveEvents/Began("ButterflyBloom", duration) on every client.
-- Tell the relay; it posts ONE alert for all bots (after 2 bots agree), and the IMPACT - SAE bot sends it to Discord.
task.spawn(function()
    local net = RS:WaitForChild("Packages", 30)
    net = net and net:WaitForChild("Networking", 30)
    local remote = net and net:WaitForChild("RE/LiveEvents/Began", 30)
    if not (remote and remote:IsA("RemoteEvent")) then return end
    remote.OnClientEvent:Connect(function(name, duration)
        if tostring(name) ~= "ButterflyBloom" then return end
        task.spawn(function()
            pcall(api, "/pv/hop/event", { event = "butterfly", duration = tonumber(duration) or 300 })
        end)
    end)
end)

-- Dec 30: ALIEN TIDAL SURGE + SLICK RICK. The game sets Workspace.TidalSurgeStartedAt (when the flood began) and
-- Workspace.BlackMarketLeavesAt (when Rick leaves), both server time, and clears them when it is over. Reads those attributes only.
-- 0 tells the relay "this server is watched, nothing here", so it knows how many servers had it.
task.spawn(function()
    local function read(name) return math.floor(tonumber(workspace:GetAttribute(name)) or 0) end
    local function tell(event)
        if event == "rick" then
            pcall(api, "/pv/hop/event", { event = "rick", jobId = JOB, leaves = read("BlackMarketLeavesAt") })
        else
            pcall(api, "/pv/hop/event", { event = "tidal", jobId = JOB, started = read("TidalSurgeStartedAt") })
        end
    end
    workspace:GetAttributeChangedSignal("TidalSurgeStartedAt"):Connect(function()
        if running and read("TidalSurgeStartedAt") > 0 then task.spawn(tell, "tidal") end
    end)
    workspace:GetAttributeChangedSignal("BlackMarketLeavesAt"):Connect(function()
        if running and read("BlackMarketLeavesAt") > 0 then task.spawn(tell, "rick") end
    end)
    task.wait(5 + math.random() * 10)
    while running do
        tell("tidal")
        if read("BlackMarketLeavesAt") > 0 then tell("rick") end
        task.wait(300)
    end
end)

-- Dec 31: EVERY EGG for the Discord zone boards (Common to Divine). Once per wave: how many of each egg SPAWNED on this server's map
-- (state "Slot"; dropped eggs can be an old wave's). Separate from the radar report above, which stays Secret and up.
task.spawn(function()
    if type(EggState) ~= "table" or type(EggState.ReadFieldEggs) ~= "function" then return end
    local function counts()
        local ok, snap = pcall(EggState.ReadFieldEggs)
        if not ok or type(snap) ~= "table" or type(snap.Records) ~= "table" then return nil end
        local out, any = {}, false
        for _, rec in pairs(snap.Records) do
            if type(rec) == "table" and tostring(rec.State) == "Slot" then
                local asset, id = findAsset(rec.AssetCategory)
                if asset then
                    local name = tostring(asset.DisplayName or id)
                    out[name] = (out[name] or 0) + 1
                    any = true
                end
            end
        end
        return any and out or nil
    end
    local doneWave = -1
    task.wait(8)   -- eggs still loading after a join
    while running do
        local t = workspace:GetServerTimeNow()
        local wave, into = math.floor(t / 300), t % 300
        if wave ~= doneWave and into >= 12 and into <= 280 then   -- 12 s: the last wave's eggs are gone by then
            local eggs = counts()
            if eggs then
                local ok, code = pcall(api, "/pv/hop/event", { event = "eggs", jobId = JOB, eggs = eggs })
                if ok and code == 200 then doneWave = wave else task.wait(15) end
            end
        end
        task.wait(2)
    end
end)

status("PV test bot | server " .. JOB .. " | light mode " .. (renderOff and "on" or "off"))
task.spawn(function()
    -- 1) arrived: tell the relay (it counts the hop and reserves this server)
    local code = api("/pv/hop/start", { placeId = PLACE, jobId = JOB })
    if code ~= 200 then status("relay not answering (HTTP " .. tostring(code) .. ")") end
    if ENV.PV_BOT_HOP == false then status("PV_BOT_HOP = false: staying in this server and reporting it") return end
    -- 2) report this server at least once before leaving it (or give up waiting after 15s)
    local t0 = os.clock()
    while running and not reportedOnce and os.clock() - t0 < 15 do task.wait(0.5) end
    -- 3) ask where to go
    local body, fails, holding = { placeId = PLACE, current = JOB }, 0, false
    while running do
        local rc, d = api("/pv/hop/next", body)
        body.page = nil
        if rc == 200 and d and type(d.server_id) == "string" then
            fails = 0
            if holding then holding = false; status("an egg worth hunting spawned: hopping until the wave ends") end
            status(("going to %s (%s/%s players)"):format(d.server_id, tostring(d.playing), tostring(d.max)))
            if teleportTo(d.server_id) then running = false; return end
            task.wait(1)
        elseif rc == 200 and d and d.fetch ~= nil then
            local pg = serverPage(tostring(d.fetch))
            body.page = pg
            if pg.error == 429 then
                local w = 30 + math.random(5, 25)
                status(("Roblox server list is rate limited: waiting %ds"):format(w))
                task.wait(w)
            end
        elseif rc == 200 and d and d.stay then
            fails = 0
            if holding and d.vipHold then holding = false end   -- say it again: why it stays changed
            if not holding then
                holding = true
                status(d.vipHold and "holding this server's big egg for the VIP: staying a few seconds"
                    or d.stopped and "the owner set this bot to stop hopping: staying and reporting"
                    or d.cooling and "teleports kept failing: staying here for a while"
                    or "nothing worth hunting this wave: staying here and watching")
            end
            task.wait(tonumber(d.wait) or 5)
        elseif rc == 200 and d and tonumber(d.wait) then
            task.wait(tonumber(d.wait))
        else
            fails = fails + 1
            local w = math.min(60, 5 * fails)
            status(("relay not answering (HTTP %s): retrying in %ds"):format(tostring(rc), w))
            task.wait(w)
        end
    end
end)
