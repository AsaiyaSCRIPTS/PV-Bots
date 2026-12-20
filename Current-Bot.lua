-- Current-Bot.lua: our own PV-Radar script (panel + bot), kept here to compare with Test-Bot.lua.
-- Run as a bot:  getgenv().PV_BOT = true; loadstring(game:HttpGet("https://raw.githubusercontent.com/AsaiyaSCRIPTS/PV-Bots/refs/heads/main/Current-Bot.lua"))()
-- It always uses its own bot (never switches to Test-Bot), also after teleports.
do local e = getgenv and getgenv() or _G; if e.PV_BOT_SCRIPT == nil then e.PV_BOT_SCRIPT = "current" end end
--[[
	PV FINDER  (Steal An Egg)  -  egg list + scanner in ONE script  [Delta / mobile friendly]

	* Scans the server you are in and sends every Secret / Eternal / Divine egg to the relay (Cosmic and lower: never).
	  It never server hops.
	* Shows the live list of eggs every PV Finder user is seeing, with Join buttons, MIN JOIN + AUTO JOIN,
	  a SHOW MIN VALUE slider and a RARITY filter.
	      free        : eggs worth up to $20B/s, 5 seconds late
	      key         : tap STATUS and paste your radar key (Kinzaro_... / Impact_... / PV_...): every egg up to your limit, no delay

	RUN:       loadstring(game:HttpGet("https://raw.githubusercontent.com/AsaiyaSCRIPTS/W-LOADER/refs/heads/main/PV-Radar"))()
	BOT MODE (bot accounts, no window, only reports eggs; hops from server to server by itself):
	           bots STAY in their server and keep reporting it until any bot finds an egg worth hunting (a Divine,
	           a Secret worth Mutant Shark or more, an Eternal worth Gorilla King or more: the relay decides). Then
	           they all hop, each to a different server, until that wave ends, and wait again.
	           getgenv().PV_BOT = true
	           getgenv().PV_BOT_HOP = false     -- optional: stay in one server instead of hopping
	           getgenv().PV_BOT_LIGHT = false   -- optional: keep drawing the game (bots turn 3D off to save power)
	           loadstring(game:HttpGet("https://raw.githubusercontent.com/AsaiyaSCRIPTS/W-LOADER/refs/heads/main/PV-Radar"))()
]]

local CONFIG = {
	DEMO       = false,

	HUB_WS     = "wss://relay.worst.homes",
	HUB_HTTP   = "https://relay.worst.homes",

	-- BOT MODE: true = no window, the account only scans its server and reports eggs (or getgenv().PV_BOT = true)
	BOT        = false,
	SCAN_EVERY   = 2,    -- seconds between scans of your server
	REPORT_EVERY = 20,   -- send the list again after this long even when nothing changed
	EMPTY_WAIT   = 10,   -- after joining, an EMPTY egg list is only reported once this many seconds passed (eggs still loading)

	-- VALUE CAP: eggs worth MORE than this per second never show and are never auto-joined,
	-- for everyone (key or free). 0 = no cap (free users are still limited by the free-version slider on the site).
	MAX_VALUE  = 0,

	-- optional: raw link to THIS script so it reloads itself after each teleport
	SCRIPT_URL = "https://raw.githubusercontent.com/AsaiyaSCRIPTS/W-LOADER/refs/heads/main/PV-Radar",

	-- 0 = no limit. A number, e.g. 60, keeps only that many Cosmic..Common cards and drops the oldest of THOSE.
	-- Secret / Eternal / Divine cards are never dropped by this: they only leave when their cycle ends.
	MAX_CARDS  = 0,
	-- LIST ORDER: "value" = the highest-value eggs are always at the top, "newest" = newest egg first.
	SORT = "value",
	-- true = an egg's card disappears the moment its cycle ends (the next 5-minute mark), instead of staying greyed out.
	REMOVE_ON_EXPIRE = true,
	TITLE      = "PV FINDER",

	-- MINIMISED BOX: the "-" button turns the window into a small icon box; tap it to open the window again.
	-- Pinned to the left edge, just above the game's Shop button (move it by changing MINI_POS).
	MINI_ICON  = "",   -- no picture: the minimised box shows MINI_TEXT
	MINI_TEXT  = "PV",
	MINI_SIZE  = 60,
	MINI_POS   = UDim2.new(0, 14, 0.39, 0),   -- the box's bottom-left corner

	-- SPEED: the window opens and the data connection starts straight away.
	-- Turn these on only if your executor runs the script before the game is ready.
	WAIT_FOR_GAME      = true,
	WAIT_FOR_CHARACTER = true,
	DEBUG_LATENCY      = false,    -- shows how long each new alert took (on the card) and prints the breakdown
	-- CARDS ONE BY ONE: after you start the script or hop, the cards are built one at a time with this many seconds
	-- between them (highest value first), instead of all in the same instant. Building 20+ cards at once is what
	-- makes the game stutter. A single new alert still appears immediately. 0 = build them all at once.
	CARD_DELAY         = 0.1,
	-- when a cycle ends, the old cards leave one by one with this many seconds between them (0 = all at once)
	REMOVE_DELAY       = 0.04,

	-- PERFORMANCE: true = no endless animations (the travelling border shine, the pulsing glows, the light sweeps and
	-- the flowing rainbow on every Golden / Silver / Rainbow card). Those never stop and are heavy on phones; with a
	-- full list they are the usual reason the FPS drops. Set to false if you want the full shine back.
	LOW_FX             = true,
	-- two-variety eggs play the "clash" (one colour from the left, one from the right) when a NEW alert arrives.
	-- Alerts that are already old when they appear (the list that loads when you start) just show the finished look,
	-- so a long list does not start dozens of animations at once. true = animate those too.
	CLASH_ON_OLD       = false,

	-- extra seconds to wait after the game has loaded (0 = none; raise it only if your executor still runs too early)
	LOAD_EXTRA_WAIT = 0,

	-- (used only when CYCLE_SYNC is false) every egg in a wave disappears together: this
	-- many seconds after the FIRST egg of a session was reported (4:45), all Join buttons
	-- turn grey and stop working
	EXPIRE_SECS = 285,

	-- CYCLE SYNC: same clock as the hopper (delta-randomjoin). The map refreshes on
	-- 5-minute wall-clock boundaries (:00, :05, :10 ...), so every egg disappears at
	-- the first boundary after it was reported. With this on, a card's Join button
	-- greys out the moment a NEW cycle starts and can no longer be used (EXPIRE_SECS
	-- above is then ignored). false = the old timer counted from the first egg.
	CYCLE_SYNC = true,
	CYCLE_SECS = 300,
	HIDE_REPEATS = false,   -- the relay already removes repeats (eggs are tracked one by one)
	MY_SERVER_FILTER = false,   -- only show eggs whose pet is also spawned in the server YOU are in (your server = this cycle's eggs)   -- hide an egg that is the same as one from the previous cycle (same server + pet + kg)

	-- AUTO JOIN never starts a join when fewer than this many seconds are left in the cycle.
	-- The game blocks stealing in the last ~10s, and the teleport itself takes a few seconds,
	-- so the default is higher than 10. Raise it if you still arrive too late.
	JOIN_CUTOFF = 20,

	-- pictures on the cards (needs an executor with request + writefile + getcustomasset)
	IMAGES     = true,
	IMAGE_MODE = "egg",   -- "egg" = egg picture (falls back to the pet picture), "pet" = pet picture only
	IMAGE_BASE = "https://stealanegg.tools/images/",
}

-- ------------------------------------------------------------ pet -> rarity
local PET_LISTS = {
	Secret = {
		"Yeti", "Cerberus", "Kraken", "TRex", "Tralaledon", "Cosmic Dragon", "Cosmic Skeleton",
		"Stag", "Mutant Shark", "Pure Jellyfish", "Centaur", "Gargoyle", "RazorFang", "Starry Fox",
		"Graveyard Brute", "BloodBloom", "Werewolf",
		-- new biome
		"Tideler", "Aurora Stag",
	},
	Eternal = {
		"Ice Dragon", "Phoenix", "Lava Dragon", "El Maja", "Mosasaurus", "Eternal Lunar Dragon",
		"Oni Tiger", "Gorilla King", "Pegasus", "Skeleton Horse", "Celestial Sunlion", "Ghost Reaper",
		"Shelltide Voyager", "Gorillastein",
		-- new biome
		"Viridian Prowler", "Abyssjaw",
	},
	Divine = {
		"Unicorn", "Kitsune", "Nightflame", "ArchAngel", "World Burner", "Royal Skywhale",
		"Voidseer Pumpkin",
		-- new biome
		"Nebuloth Kraken", "Xenorath", "Obsidian Rex", "Prismare",
	},
}

-- tiers that may be dropped early by MAX_CARDS. Everything else (Secret / Eternal / Divine / unknown) is protected.
local LOW_TIER = { Cosmic = true, Mythic = true, Legendary = true, Epic = true, Rare = true, Uncommon = true, Common = true }

local function norm(s)
	return (tostring(s or ""):lower():gsub("[^%w]", ""))
end

local PET_TIER = {}
for tier, names in pairs(PET_LISTS) do
	for _, n in ipairs(names) do PET_TIER[norm(n)] = tier end
end

-- ------------------------------------------------------------ pet -> picture file
-- Same files the finder uses for its Discord alerts (stealanegg.tools). Key = lowercase pet name.
-- A pet that is not listed falls back to  Name_With_Underscores_Pet.png
local PET_IMAGES = {
	["world burner"] = "World_Burner.png",
	["archangel"] = "ArchAngel.png",
	["royal skywhale"] = "Royal_Skywhale.png",
	["nightflame"] = "Nightflame.png",
	["kitsune"] = "Kitsune.png",
	["unicorn"] = "Unicorn.png",
	["celestial sunlion"] = "Celestial_Sunlion.png",
	["skeleton horse"] = "Skeleton_Horse.png",
	["pegasus"] = "Pegasus.png",
	["oni tiger"] = "Oni_Tiger.png",
	["eternal lunar dragon"] = "Eternal_Lunar_Dragon.png",
	["gorilla king"] = "Gorilla_King.png",
	["mosasaurus"] = "Mosasaurus.png",
	["el maja"] = "El_Maja.png",
	["lava dragon"] = "Lava_Dragon.png",
	["ice dragon"] = "Ice_Dragon.png",
	["phoenix"] = "Phoenix.png",
	["king snake"] = "King_Snake_Pet.png",
	["yeti"] = "Yeti_Pet.png",
	["cerberus"] = "Cerberus.png",
	["kraken"] = "Kraken.png",
	["trex"] = "TRex_Pet.png",
	["tralaledon"] = "Tralaledon_Pet.png",
	["cosmic skeleton"] = "Cosmic_Skeleton_Boss_Pet.png",
	["cosmic dragon"] = "Cosmic_Dragon_Pet.png",
	["stag"] = "Stag_Pet.png",
	["mutant shark"] = "Mutant_Shark.png",
	["pure jellyfish"] = "Pure_Jellyfish.png",
	["gargoyle"] = "Gargoyle.png",
	["razorfang"] = "RazorFang.png",
	["centaur"] = "Centaur.png",
	["starry fox"] = "Starry_Fox.png",
	["voidseer pumpkin"] = "Voidseer_Pumpkin_Pet.png",
	["gorillastein"] = "Abomination_Kong_Pet.png",
	["shelltide voyager"] = "Shelltide_Voyager_Pet.png",
	["ghost reaper"] = "Ghost_Reaper_Pet.png",
	["werewolf"] = "Werewolf_Pet.png",
	["bloodbloom"] = "BloodBloom_Pet.png",
	["graveyard brute"] = "Graveyard_Brute_Pet.png",
	["bone emperor"] = "Bone_Emperor_Pet.png",
	["zombified bone emperor"] = "Zombified_Bone_Emperor_Pet.png",
	["phantom dragon"] = "Phantom_Dragon_Pet.png",
	["zombified phantom dragon"] = "Zombified_Phantom_Dragon_Pet.png",
	["zombified grave cerberus"] = "Zombified_Grave_Cerberus_Pet.png",
	["soul phantom"] = "Soul_Phantom_Pet.png",
	["grave cerberus"] = "Grave_Cerberus_Pet.png",
	["zombified tombstone bear"] = "Zombified_Tombstone_Bear_Pet.png",
	["zombified night fang"] = "Zombified_Night_Fang_Pet.png",
	["zombified pumpkin fiend"] = "Zombified_Pumpkin_Fiend_Pet.png",
	["pumpkin golem"] = "Pumpkin_Golem_Pet.png",
}

-- ------------------------------------------------------------ egg varieties (mutations)
-- bg / fg = chip colours. rainbow = true gives the chip a rainbow gradient.
-- A variety that is not listed still shows, as a plain grey chip, so new ones never get lost.
local MUTATIONS = {
	silver  = { name = "Silver",  bg = Color3.fromRGB(205, 210, 220), fg = Color3.fromRGB(10, 10, 12) },
	golden  = { name = "Golden",  bg = Color3.fromRGB(255, 196, 36),  fg = Color3.fromRGB(10, 10, 12) },
	rainbow = { name = "Rainbow", bg = Color3.fromRGB(255, 255, 255), fg = Color3.fromRGB(10, 10, 12), rainbow = true },
	diamond = { name = "Diamond", bg = Color3.fromRGB(96, 205, 255),  fg = Color3.fromRGB(10, 10, 12) },
}
local MUT_ALIAS = { gold = "golden", gilded = "golden" }

-- "Golden" / "gold" / " RAINBOW " -> display name + style. Returns nil for none / normal / empty.
local function readMutation(m)
	m = tostring(m or ""):gsub("^%s+", ""):gsub("%s+$", "")
	local k = norm(m)
	if k == "" or k == "none" or k == "normal" or k == "regular" or k == "default" then return nil end
	k = MUT_ALIAS[k] or k
	local s = MUTATIONS[k]
	if s then return s.name, s end
	return m, { name = m, bg = Color3.fromRGB(90, 90, 100), fg = Color3.fromRGB(255, 255, 255) }
end

-- "Rainbow, Golden" / "Rainbow & Golden" / { "Rainbow", "Golden" } -> { {name=, style=}, ... }  (none -> empty list)
local function readMutations(raw)
	local parts = {}
	if type(raw) == "table" then
		for _, v in ipairs(raw) do parts[#parts + 1] = tostring(v) end
	else
		local str = tostring(raw or ""):gsub("%s+[Aa][Nn][Dd]%s+", ","):gsub("[/&+|;]", ",")
		for piece in str:gmatch("[^,]+") do parts[#parts + 1] = piece end
	end
	local list, seen = {}, {}
	for _, p in ipairs(parts) do
		local name, style = readMutation(p)
		if name and not seen[name:lower()] then
			seen[name:lower()] = true
			list[#list + 1] = { name = name, style = style }
		end
	end
	return list
end

-- "Golden Stag" -> "Golden", "Stag"
local function splitMutationPrefix(name)
	local low = name:lower()
	for word in pairs(MUTATIONS) do
		if low:sub(1, #word + 1) == word .. " " then
			return name:sub(1, #word), name:sub(#word + 2)
		end
	end
	for word, k in pairs(MUT_ALIAS) do
		if low:sub(1, #word + 1) == word .. " " then
			return MUTATIONS[k].name, name:sub(#word + 2)
		end
	end
end

-- ------------------------------------------------------------ startup
-- Only what the window itself needs: the local player. The game-loaded and character
-- waits are optional now (see CONFIG), because the window and the data feed do not
-- need the game world at all.
if CONFIG.WAIT_FOR_GAME and not game:IsLoaded() then game.Loaded:Wait() end
do
	local P = game:GetService("Players")
	while not P.LocalPlayer do task.wait() end
	local lp = P.LocalPlayer
	if not (gethui and pcall(gethui)) then lp:WaitForChild("PlayerGui") end
	if CONFIG.WAIT_FOR_CHARACTER and not (getgenv and getgenv().PV_BOT == true) then
		local t0 = os.clock()
		while not lp.Character and os.clock() - t0 < 20 do task.wait(0.2) end
	end
	local extra = tonumber(CONFIG.LOAD_EXTRA_WAIT) or 0
	if extra > 0 then task.wait(extra) end
end

-- ------------------------------------------------------------------ services
local Players         = game:GetService("Players")
local HttpService     = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local TweenService    = game:GetService("TweenService")
local UIS             = game:GetService("UserInputService")
local TextService     = game:GetService("TextService")
local LocalPlayer     = Players.LocalPlayer

local env = (getgenv and getgenv()) or _G

local function hopperRunning() return false end   -- (kept so nothing else breaks: there is no hopper check any more)
if env.PV_BOT ~= nil then CONFIG.BOT = env.PV_BOT == true end

-- TEST (Dec 20, 2026): bots run the test bot script from the PV-Bots repo (their scanner, reporting to our relay).
-- getgenv().PV_BOT_SCRIPT = "current" keeps this script's own bot. If the test script can't be downloaded, this one runs.
if CONFIG.BOT and env.PV_BOT_SCRIPT ~= "current" and not env.PV_TESTBOT_RUNNING then
	local okS, src = pcall(function() return game:HttpGet("https://raw.githubusercontent.com/AsaiyaSCRIPTS/PV-Bots/refs/heads/main/Test-Bot.lua") end)
	local f = okS and type(src) == "string" and type(loadstring) == "function" and loadstring(src)
	if f then return f() end
	warn("[PV Finder] could not load the test bot script: running the normal bot")
end

if env.EGG_HUB_RUNNING then return end
env.EGG_HUB_RUNNING = true

-- ================================================================== SCANNER
-- Reads the game's own egg data and reports the Secret+ eggs of this server to the relay. Runs for everyone:
--   panel        : stays in its server and keeps reporting (Robbed shows up live)
--   BOT mode     : no window; waits in its server (reporting it) until the relay says a hunt is on (an egg worth
--                  hunting was found this wave), then HOPS from server to server (the relay hands each bot a different
--                  one) until the wave ends. Never hops with getgenv().PV_BOT_HOP = false
-- Everything is inside one function on purpose, so this script stays under Lua's 200-locals limit.
local function startScanner()
	local RS = game:GetService("ReplicatedStorage")
	local rq = (syn and syn.request) or (http and http.request) or http_request or request
	if not rq then warn("[PV Finder] this executor can't make web requests: eggs are not reported") return end
	local LOW = { common = true, uncommon = true, rare = true, epic = true, legendary = true, mythic = true, cosmic = true }   -- never sent
	-- only used when the game's own Mutations.EarningsFor can't be read
	local MUT = {
		Silver = 1.2, Golden = 2.5, Rainbow = 3.5, Monstrous = 3, Boss = 2.75, Scrambled = 2.75, Enchanted = 2.85,
		Sakura = 1.25, GreatBloom = 2.5, Nitro = 2.75, Spectral = 2.75, Parasite = 3, Fractured = 2.75, Bloom = 1.25, SpiritBloom = 2.5,
	}
	local S = { sent = {}, missing = {} }   -- scanner state (one table: fewer locals)
	local function payout(scale)
		if scale <= 5 then return scale ^ 1.85 end
		return 5 ^ 1.85 * (scale / 5) ^ 1.2
	end
	local function mod(pathList)
		local node = RS
		for _, part in ipairs(pathList) do
			node = node and node:FindFirstChild(part)
		end
		if not (node and node:IsA("ModuleScript")) then return nil end
		local ok, v = pcall(require, node)
		return (ok and type(v) == "table") and v or nil
	end
	-- mutations come as a list {"Golden", "Silver"} or as a set {Golden = true}
	local function mutNames(m)
		local out = {}
		if type(m) ~= "table" then return out end
		if #m > 0 then
			for _, v in ipairs(m) do out[#out + 1] = tostring(v) end
		else
			for k, v in pairs(m) do
				if v == true then out[#out + 1] = tostring(k) elseif type(v) == "string" then out[#out + 1] = v end
			end
			table.sort(out)
		end
		return out
	end
	local function earning(cfg, rec, muts)
		local base = cfg and tonumber(cfg.EarningRate) or 0
		if base <= 0 then return 0 end
		local scale = tonumber(rec.AssetScale) or 1
		if scale <= 0 then scale = 1 end
		local mult
		-- the game's own multiplier: new mutations are always priced right
		if S.mut and type(S.mut.EarningsFor) == "function" and type(rec.Mutations) == "table" then
			local ok, v = pcall(S.mut.EarningsFor, rec.Mutations)
			if ok and type(v) == "number" and v > 0 and v < 1e6 then mult = v end
		end
		if not mult then
			mult = 1
			for _, id in ipairs(muts) do local x = MUT[id] if x then mult = mult + math.max(0, x - 1) end end
			mult = math.max(1, mult)
		end
		return math.max(math.round(base * payout(scale) * mult), 1)
	end
	local function weight(id, rec)
		if not (S.rec and type(S.rec.WeightKgForScale) == "function") then return nil end
		local ok, n = pcall(S.rec.WeightKgForScale, id, tonumber(rec.AssetScale) or 1)
		n = ok and tonumber(n) or nil
		if n and n > 0 and n < 1e7 then return math.floor(n * 100 + 0.5) / 100 end
		return nil
	end
	-- the egg's zone for the website. Order: the game's AreaId (named zones) > pets that only live in one zone >
	-- any Biome/Zone/World field > the AreaId made readable ("FrozenPeaksBiome" -> "Frozen Peaks"), so a zone
	-- added by a game update still shows up with a sensible name instead of nothing.
	S.AREAS = {
		cherryblossom = "Cherry Blossom", lightdark = "Light Dark", angelsdemons = "Light Dark", titantemple = "Titan Temple",
		enchantedforest = "Enchanted Forest", tundra = "Tundra", tundrabiome = "Tundra", tundraworld = "Tundra", tundrazone = "Tundra",
		nutcrackerkingdom = "Nutcracker Kingdom", nutcracker = "Nutcracker Kingdom", candycaneforest = "Candycane Forest",
		candycane = "Candycane Forest", christmasvillage = "Christmas Village", alien = "Alien", alienbiome = "Alien",
		alienworld = "Alien", alienplanet = "Alien", alienplanetbiome = "Alien", alienlagoon = "Alien Lagoon",
	}
	-- zone IDs that change their ending between game versions (checked in this order)
	S.AREA_PARTS = { { "nutcracker", "Nutcracker Kingdom" }, { "candycane", "Candycane Forest" },
		{ "christmasvillage", "Christmas Village" }, { "alienlagoon", "Alien Lagoon" }, { "tundra", "Tundra" }, { "alien", "Alien" } }
	S.PET_ZONE = {
		flurryhare = "Tundra", frostwingowl = "Tundra", tundraox = "Tundra", glacierwalrus = "Tundra", glacierelk = "Tundra",
		glacierhornrhino = "Tundra", frostbite = "Tundra", theabominable = "Tundra",
		bloomfin = "Alien", vexlet = "Alien", bloomspire = "Alien", glacigon = "Alien", redmaw = "Alien", aurorastag = "Alien",
		viridianprowler = "Alien", obsidianrex = "Alien", jellynova = "Alien", flarefish = "Alien", tideler = "Alien",
		abyssjaw = "Alien", prismare = "Alien", nebulothkraken = "Alien",
	}
	local function zoneOf(cfg, rec, petName)
		local area = rec and rec.AreaId
		local key = norm(area)
		if key ~= "" then
			if S.AREAS[key] then return S.AREAS[key] end
			for _, p in ipairs(S.AREA_PARTS) do if key:find(p[1], 1, true) then return p[2] end end
		end
		local byPet = S.PET_ZONE[norm(petName)]
		if byPet then return byPet end
		for _, src in ipairs({ cfg or {}, rec or {} }) do
			for _, f in ipairs({ "Biome", "Zone", "World", "Area", "Island", "Map" }) do
				local ok, v = pcall(function() return src[f] end)
				if ok and type(v) == "table" then v = v.DisplayName or v.Name or v._id end
				if ok and type(v) == "string" and v ~= "" then return v end
			end
		end
		if key ~= "" then
			local t = tostring(area):gsub("[_%s]*[Bb]iome$", ""):gsub("[_%s]*[Zz]one$", ""):gsub("[_%s]*[Ww]orld$", "")
			t = t:gsub("[_%-]+", " "):gsub("(%l)(%u)", "%1 %2"):match("^%s*(.-)%s*$")
			if t ~= "" then return t:sub(1, 40) end
		end
		return nil
	end
	local function rarity(cfg)
		local r = cfg and cfg.Rarity
		if type(r) == "table" then return r._id or r.id or r.Name end
		return r
	end
	local function load()
		local data = RS:WaitForChild("Data", 30)
		local client = RS:WaitForChild("Client", 30)
		if not (data and client and data:WaitForChild("Assets", 30) and client:WaitForChild("EggState", 30)) then return false end
		S.assets, S.eggs = mod({ "Data", "Assets" }), mod({ "Client", "EggState" })
		S.mut, S.rec = mod({ "Shared", "Modules", "Mutations" }), mod({ "Shared", "Util", "EggRecords" })
		return S.assets ~= nil and S.eggs ~= nil
	end
	-- the Secret+ eggs here { [uid] = egg }, and how many eggs in total. nil = the game's data could not be read
	local function read()
		local ok, d = pcall(S.eggs.ReadFieldEggs)
		if not ok or type(d) ~= "table" or type(d.Records) ~= "table" then return nil end
		local out, total, dir = {}, 0, S.assets.Directory
		for key, rec in pairs(d.Records) do
			local st = type(rec) == "table" and rec.State ~= nil and tostring(rec.State) or nil
			if type(rec) == "table" and (st == nil or st == "Slot" or st == "Dropped") then
				total = total + 1
				local cfg = dir and dir[rec.AssetCategory]
				local tier = rarity(cfg)
				if tier and not LOW[tostring(tier):lower()] then
					local muts = mutNames(rec.Mutations)
					local u = tostring(rec.Uid or key)
					local petName = tostring((cfg and (cfg.DisplayName or cfg._id)) or rec.AssetCategory or "Egg")
					out[u] = {
						u = u, n = petName,
						t = tostring(tier), v = earning(cfg, rec, muts), m = table.concat(muts, ", "),
						b = cfg and tonumber(cfg.EarningRate) or nil,   -- the pet's base earnings: the relay's hunt rule
						k = weight(tostring(rec.AssetCategory), rec),
						s = tonumber(rec.AssetScale) or nil,
						z = zoneOf(cfg, rec, petName),
					}
				end
			end
		end
		return out, total
	end
	local function listOf(map)
		local list = {}
		for _, e in pairs(map) do list[#list + 1] = e end
		table.sort(list, function(a, b) return a.u < b.u end)
		return list
	end
	local function post(list)
		local ok, body = pcall(HttpService.JSONEncode, HttpService, {
			uid = tostring(LocalPlayer.UserId), name = LocalPlayer.Name, placeId = tostring(game.PlaceId), jobId = game.JobId, eggs = list,
			players = #Players:GetPlayers(),
		})
		if not ok then return nil end
		local okR, res = pcall(rq, { Url = CONFIG.HUB_HTTP .. "/pv/report", Method = "POST", Timeout = 20, Headers = { ["Content-Type"] = "application/json" }, Body = body })
		local code = okR and type(res) == "table" and tonumber(res.StatusCode or res.status) or nil
		if code == 200 then
			S.sent = {}
			for _, e in ipairs(list) do S.sent[e.u] = e end
		end
		return code
	end
	-- ROBBED DOUBLE-CHECK: an egg the relay has that is missing from a scan is NOT reported gone straight away.
	-- It stays in the report until it was missing in 3 looks spread over at least 5 seconds, so a quick state change
	-- never shows as Robbed. A look where the game's data could not be read never counts (read() returns nil).
	local function build(now)
		local out = {}
		for u, e in pairs(now) do out[u] = e; S.missing[u] = nil end
		for u, e in pairs(S.sent) do
			if not now[u] then
				local m = S.missing[u]
				if not m then m = { first = os.clock(), n = 0 } S.missing[u] = m end
				m.n = m.n + 1
				if m.n >= 3 and os.clock() - m.first >= 5 then S.missing[u] = nil   -- confirmed gone
				else out[u] = e end
			end
		end
		return listOf(out)
	end

	-- -------------------------------------------------------------- staying (panel, or a bot with PV_BOT_HOP = false)
	local function stay()
		local joinedAt, seen, lastSig, lastSent = os.clock(), false, nil, -math.huge
		while env.EGG_HUB_RUNNING do
			local now, total = read()
			if now then
				if total > 0 then seen = true end
				-- an empty list right after joining usually means the eggs have not loaded yet: never tell the relay
				-- "this server has nothing" then (it would remove eggs another user here already reported)
				if seen or os.clock() - joinedAt >= CONFIG.EMPTY_WAIT then
					local list = build(now)
					local ids = {}
					for _, e in ipairs(list) do ids[#ids + 1] = e.u end
					local sig = table.concat(ids, "|")
					if sig ~= lastSig or os.clock() - lastSent >= CONFIG.REPORT_EVERY then
						local code = post(list)
						if code == 200 then
							lastSig, lastSent = sig, os.clock()
							if CONFIG.BOT then print(("[PV Finder] reported %d egg(s)"):format(#list)) end
						elseif code ~= 429 then
							lastSent = os.clock() - CONFIG.REPORT_EVERY + 3   -- relay unreachable: try again in a few seconds
						end
					end
				end
			end
			task.wait(CONFIG.SCAN_EVERY)
		end
	end

	-- -------------------------------------------------------------- hopping (BOT mode)
	local H = { file = "PVFinder_bot_" .. tostring(LocalPlayer.UserId) .. ".txt", queued = false }
	H.say = function(msg) print("[PV Finder BOT] " .. msg) end
	H.call = function(method, url, data, auth)
		local opt = { Url = url, Method = method, Timeout = 20, Headers = { ["Accept"] = "application/json" } }
		if data ~= nil then
			opt.Headers["Content-Type"] = "application/json"
			opt.Body = HttpService:JSONEncode(data)
		end
		if auth then opt.Headers["Authorization"] = "Bearer " .. auth end
		local ok, res = pcall(rq, opt)
		if not ok or type(res) ~= "table" then return 0, nil end
		local code = tonumber(res.StatusCode or res.status) or 0
		local okJ, d = pcall(function() return HttpService:JSONDecode(tostring(res.Body or res.body or "")) end)
		return code, (okJ and type(d) == "table") and d or nil
	end
	-- sign up (automatic): the relay gives this account a bot token, kept in a file
	H.token = function(fresh)
		if not fresh then
			if type(env.PV_BOT_TOKEN) == "string" then return env.PV_BOT_TOKEN end
			local ok, t = pcall(function() if isfile and readfile and isfile(H.file) then return readfile(H.file) end end)
			if ok and type(t) == "string" and t:match("^pvb_[%w_%-]+$") then env.PV_BOT_TOKEN = t return t end
		end
		for i = 1, 5 do
			local code, d = H.call("POST", CONFIG.HUB_HTTP .. "/pv/bot/register", { uid = tostring(LocalPlayer.UserId), name = LocalPlayer.Name })
			if (code == 201 or code == 200) and d and type(d.token) == "string" then
				env.PV_BOT_TOKEN = d.token
				pcall(function() if writefile then writefile(H.file, d.token) end end)
				H.say("signed up")
				return d.token
			end
			H.say("sign up failed (HTTP " .. tostring(code) .. "), retrying")
			task.wait(math.min(5 * i, 20))
		end
		return nil
	end
	H.api = function(pathStr, data)
		local tok = H.token(false)
		if not tok then return 0, nil end
		local code, d = H.call("POST", CONFIG.HUB_HTTP .. pathStr, data, tok)
		if code == 401 then   -- token unknown (relay was reset): sign up again once
			env.PV_BOT_TOKEN = nil
			tok = H.token(true)
			if tok then code, d = H.call("POST", CONFIG.HUB_HTTP .. pathStr, data, tok) end
		end
		return code, d
	end
	-- light mode: bots don't need to draw the game
	H.light = function()
		if env.PV_BOT_LIGHT == false then return end
		pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end)
		pcall(function() game:GetService("RunService"):Set3dRenderingEnabled(false) end)
	end
	-- scan this server once, send it, look twice more (after 4s and 1.5s) and report the eggs gone in both looks
	H.scan = function()
		local t0, now = os.clock(), nil
		while os.clock() - t0 < 12 do
			local a, total = read()
			if a and total > 0 then
				task.wait(0.4)   -- let the game finish sending its data
				now = read() or a
				break
			end
			task.wait(0.6)
		end
		if not now then H.say("no eggs loaded here, not reporting") return end
		local code
		for i = 1, 4 do
			code = post(listOf(now))
			if code == 200 then break end
			task.wait(i * 1.5)
		end
		if code ~= 200 then H.say("report failed (HTTP " .. tostring(code) .. ")") return end
		local n = 0 for _ in pairs(now) do n = n + 1 end
		H.say(("reported %d egg(s)"):format(n))
		task.wait(4)
		local a = read()
		task.wait(1.5)
		local b = read()
		if not (a and b) then return end
		local final, changed = {}, false
		for u, e in pairs(now) do
			if a[u] or b[u] then final[u] = e else changed = true end
		end
		for u, e in pairs(b) do if not final[u] then final[u] = e; changed = true end end
		if changed then
			task.wait(0.5)
			if post(listOf(final)) == 200 then H.say("robbed/new eggs updated") end
		end
	end
	-- NO HUNT (nothing worth hopping for this wave yet): stay in this server for `secs`, keep reporting it, so an egg
	-- worth hunting that spawns HERE starts the hunt for every bot
	H.hold = function(secs)
		local t0 = os.clock()
		while env.EGG_HUB_RUNNING and os.clock() - t0 < secs do
			local now, total = read()
			if now and total > 0 then
				local list = build(now)
				local ids = {}
				for _, e in ipairs(list) do ids[#ids + 1] = e.u end
				local sig = table.concat(ids, "|")
				if sig ~= H.sig or os.clock() - (H.sentAt or -math.huge) >= CONFIG.REPORT_EVERY then
					if post(list) == 200 then H.sig, H.sentAt = sig, os.clock() end
				end
			end
			task.wait(CONFIG.SCAN_EVERY)
		end
	end
	-- one page of Roblox's public server list (what the relay asked for)
	H.page = function(cursor)
		local url = ("https://games.roblox.com/v1/games/%s/servers/Public?sortOrder=Asc&limit=100"):format(tostring(game.PlaceId))
		if cursor and cursor ~= "" then url = url .. "&cursor=" .. HttpService:UrlEncode(cursor) end
		local code, d = H.call("GET", url, nil, nil)
		if code ~= 200 or not d or type(d.data) ~= "table" then return { cursor = cursor, error = code } end
		local list = {}
		for _, s in ipairs(d.data) do
			if type(s) == "table" and type(s.id) == "string" and s.id ~= game.JobId then
				list[#list + 1] = { id = s.id, playing = tonumber(s.playing) or 0, max = tonumber(s.maxPlayers) or 0 }
			end
		end
		return { cursor = cursor, next = d.nextPageCursor or "", servers = list }
	end
	-- after the teleport, run this script again in the new server (still as a bot)
	H.queue = function()
		if H.queued then return end
		local q = queue_on_teleport or queueonteleport or (syn and syn.queue_on_teleport)
		if not q then H.say("this executor has no queue_on_teleport: turn on auto-execute so the bot keeps going") return end
		local url = (CONFIG.SCRIPT_URL ~= "" and CONFIG.SCRIPT_URL) or env.EGG_SCRIPT_URL or ""
		if url == "" then return end
		H.queued = pcall(q, ([[
local e = getgenv and getgenv() or _G
e.PV_BOT = true
e.PV_BOT_HOP = %s
e.PV_BOT_LIGHT = %s
e.PV_BOT_SCRIPT = %q
for i = 1, 6 do
	local ok, src = pcall(function() return game:HttpGet("%s") end)
	if ok and type(src) == "string" then
		local f = loadstring(src)
		if f then f() return end
	end
	task.wait(math.min(5 * i, 20) + math.random(1, 4))
end
warn("[PV Finder BOT] could not download the script after 6 tries")
]]):format(tostring(env.PV_BOT_HOP ~= false), tostring(env.PV_BOT_LIGHT ~= false), tostring(env.PV_BOT_SCRIPT or ""), url))
	end
	-- try to get into one server. true = teleport is happening (this script ends with this server)
	H.go = function(job)
		H.queue()
		local failed, result = false, nil
		local conn = TeleportService.TeleportInitFailed:Connect(function(plr, r)
			if plr == LocalPlayer then failed, result = true, r end
		end)
		local ok, err = pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, job, LocalPlayer) end)
		if not ok then failed = true; H.say("teleport error: " .. tostring(err)) end
		local t0 = os.clock()
		while not failed and os.clock() - t0 < 20 do task.wait(0.2) end
		conn:Disconnect()
		-- still here after 20s, or Roblox said no: give the server back and pick another
		local full = result == Enum.TeleportResult.GameFull
		H.api("/pv/hop/release", { jobId = job, failed = true, full = full })
		if result == Enum.TeleportResult.Flooded or tostring(err or ""):lower():find("flood", 1, true) then
			local w = 60 + math.random(5, 20)
			H.say(("Roblox says too many teleports: waiting %ds"):format(w))
			task.wait(w)
		else
			H.say("could not join (" .. tostring(result or "timeout") .. "), trying another server")
		end
		return false
	end
	H.run = function()
		H.light()
		if not H.token(false) then H.say("could not sign up with the relay: staying in this server") return stay() end
		-- 1) this server: scan it unless another bot or a player already covers it
		local code, d = H.api("/pv/hop/start", { placeId = tostring(game.PlaceId), jobId = game.JobId })
		if code == 200 and d and d.scan then H.scan()
		elseif code == 200 and d then H.say("skipping this server: " .. tostring(d.reason))
		else H.say("relay not answering (HTTP " .. tostring(code) .. ")") end
		-- 2) the next server
		local body = { placeId = tostring(game.PlaceId), current = game.JobId }
		local fails = 0
		while env.EGG_HUB_RUNNING do
			code, d = H.api("/pv/hop/next", body)
			body.page = nil
			if code == 200 and d and type(d.server_id) == "string" then
				fails = 0
				if H.holding then H.holding = false; H.say("an egg worth hunting spawned: hopping until the wave ends") end
				H.say(("going to %s (%s/%s players)"):format(d.server_id, tostring(d.playing), tostring(d.max)))
				if H.go(d.server_id) then return end
			elseif code == 200 and d and d.fetch ~= nil then
				local pg = H.page(tostring(d.fetch))
				body.page = pg
				if pg.error == 429 then
					local w = 30 + math.random(5, 25)
					H.say(("Roblox server list is rate limited: waiting %ds"):format(w))
					task.wait(w)
				end
			elseif code == 200 and d and d.stay then
				fails = 0
				if not H.holding then H.holding = true; H.say("nothing worth hunting this wave: staying here and watching") end
				H.hold(tonumber(d.wait) or 5)
			elseif code == 200 and d and tonumber(d.wait) then
				task.wait(tonumber(d.wait))
			else
				fails = fails + 1
				local w = math.min(60, 5 * fails)
				H.say(("relay not answering (HTTP %s): retrying in %ds"):format(tostring(code), w))
				task.wait(w)
			end
		end
	end

	task.spawn(function()
		while not load() do
			if not env.EGG_HUB_RUNNING then return end
			warn("[PV Finder] game egg data not found - retrying in 30s")
			task.wait(30)
		end
		print("[PV Finder] scanner on")
		if CONFIG.BOT and env.PV_BOT_HOP ~= false then H.run() else stay() end
	end)
end
startScanner()
if CONFIG.BOT then
	print("[PV Finder] BOT mode: reporting eggs only, no window" .. (env.PV_BOT_HOP ~= false and " (hopping)" or " (staying)"))
	return
end

local stopped = false

-- ================================================================== RADAR PANEL (black, v3)
-- The classic black PV Finder window, now signed in with radar keys (Kinzaro_ / Impact_ / PV_) and
-- painted with the radar's own colours and background picture (worst.homes dashboard -> Look).
-- The owner's website Window can send this account to a server (staff auto join).
-- ================================================================== LANGUAGE (English / Español)
-- Every text the panel shows comes from I18N.T. The first run picks Spanish when Roblox is set to a Spanish
-- language (es-*), English otherwise. The EN / ES button in the title bar switches it live; the choice is saved.
-- To add a language: add a table next to `en` / `es` with the same keys, and add it to I18N.order.
local I18N = { lang = "en", order = { "en", "es" }, reg = {}, hooks = {}, file = "PVFinder_lang.txt" }
I18N.T = {
	en = {
		minjoin = "MIN JOIN", autojoin = "AUTO JOIN", showmin = "SHOW MIN VALUE", rarity = "RARITY",
		status = "STATUS", timeleft = "TIME LEFT", retry = "Retry", free = "Free", unlimited = "Unlimited",
		yourturn = "YOUR FREE TURN", inline = "IN LINE", e_line = "In line for a free seat: #%d, about %s. Keep the script running.", e_lineO = "A free seat is opening for you...",
		hint = "Tap SHOW MIN VALUE or RARITY to filter the list.",
		e_checking = "Checking access...", e_offline = "Can't reach the server. Retrying...",
		e_waiting = "Waiting for eggs...", e_nomatch = "No eggs match your filters",
		sl_show = "SHOW MIN / SEC", sl_join = "JOIN MIN / SEC",
		sort_new = "SHOW:  NEWEST FIRST", sort_val = "SHOW:  STRONGEST FIRST",
		r_all = "All", r_top = "Rare (S/E/D)",
		a_keyonly = "KEY ONLY", a_whitelist = "WHITELIST", a_farm = "FARM", a_once = "ONCE", a_wait = "WAIT", a_off = "OFF",
		a_title = "AUTO JOIN", a_oncebtn = "JOIN ONCE", a_oncedesc = "Joins one egg, then turns off for good.",
		a_farmbtn = "JOIN FARM", a_farmdesc = "Re-arms itself when the next cycle's S/E/D egg spawns.", a_offbtn = "TURN OFF",
		join = "Join", robbed = "Robbed", ago_s = "%ds ago", ago_m = "%dm ago",
		b_verifying = "Verifying", b_verified = "Verified!", b_hello = "Hello <b>%s</b>", b_welcomeback = "Welcome back",
		b_ended = "Key ended",
		b_ended_body = "Your key has ended. You are back on the free version. Get a new key on Discord, then tap STATUS.",
		b_welcome = "Hello <b>%s</b> and thank you for running %s",
		b_free_all = "You are currently on <b>Free Mode</b> and can see every egg with a delay of <b>%s</b>.",
		b_free_cap = "You are currently on <b>Free Mode</b> and can only see up to <b>$%s/s</b> with a delay of <b>%s</b>.",
		b_nodelay = "no delay", b_note = "Tap STATUS and enter a key to see every egg with no delay.",
		b_blocked = "Can't join this server",
		b_blocked_body = "You have been blacklisted by the game, this server is only for Whitelist users.",
		b_freemode = "You are on Free mode", b_free_body = "Eggs up to <b>$%s/s</b>, shown <b>%s</b> late.",
	},
	es = {
		minjoin = "MÍN. UNIRSE", autojoin = "AUTO UNIRSE", showmin = "VALOR MÍN.", rarity = "RAREZA",
		status = "ESTADO", timeleft = "TIEMPO RESTANTE", retry = "Reintentar", free = "Gratis", unlimited = "Ilimitado",
		yourturn = "TU TURNO GRATIS", inline = "EN LA COLA", e_line = "En la cola para un asiento gratis: #%d, unos %s. Deja el script abierto.", e_lineO = "Se está liberando un asiento para ti...",
		hint = "Toca VALOR MÍN. o RAREZA para filtrar la lista.",
		e_checking = "Comprobando acceso...", e_offline = "No se puede conectar al servidor. Reintentando...",
		e_waiting = "Esperando huevos...", e_nomatch = "Ningún huevo coincide con tus filtros",
		sl_show = "MOSTRAR MÍN / SEG", sl_join = "UNIRSE MÍN / SEG",
		sort_new = "VER:  MÁS NUEVOS", sort_val = "VER:  MÁS FUERTES",
		r_all = "Todas", r_top = "Raras (S/E/D)",
		a_keyonly = "SOLO KEY", a_whitelist = "WHITELIST", a_farm = "FARMEO", a_once = "UNA VEZ", a_wait = "ESPERA", a_off = "NO",
		a_title = "AUTO UNIRSE", a_oncebtn = "UNA VEZ", a_oncedesc = "Se une a un huevo y luego se apaga.",
		a_farmbtn = "FARMEO", a_farmdesc = "Se vuelve a activar cuando sale el huevo S/E/D del siguiente ciclo.", a_offbtn = "APAGAR",
		join = "Unirse", robbed = "Robado", ago_s = "hace %ds", ago_m = "hace %dm",
		b_verifying = "Verificando", b_verified = "¡Verificado!", b_hello = "Hola <b>%s</b>", b_welcomeback = "Bienvenido de nuevo",
		b_ended = "Tu key terminó",
		b_ended_body = "Tu key terminó. Volviste a la versión gratis. Consigue otra key en Discord y toca ESTADO.",
		b_welcome = "Hola <b>%s</b>, gracias por usar %s",
		b_free_all = "Estás en el <b>Modo Gratis</b> y puedes ver todos los huevos con un retraso de <b>%s</b>.",
		b_free_cap = "Estás en el <b>Modo Gratis</b> y solo puedes ver huevos de hasta <b>$%s/s</b> con un retraso de <b>%s</b>.",
		b_nodelay = "sin retraso", b_note = "Toca ESTADO y pon una key para ver todos los huevos sin retraso.",
		b_blocked = "No puedes unirte a este servidor",
		b_blocked_body = "El juego te puso en la blacklist; este servidor es solo para usuarios de la Whitelist.",
		b_freemode = "Estás en el Modo Gratis", b_free_body = "Huevos de hasta <b>$%s/s</b>, con <b>%s</b> de retraso.",
	},
}
-- L("key") = the text in the current language; L("key", a, b) fills in %s / %d
local function L(k, ...)
	local s = (I18N.T[I18N.lang] or I18N.T.en)[k] or I18N.T.en[k] or k
	if select("#", ...) > 0 then return s:format(...) end
	return s
end
-- a label whose whole text is one key: set now, and again on every language switch
I18N.bind = function(inst, key)
	I18N.reg[#I18N.reg + 1] = { inst, key }
	inst.Text = L(key)
	return inst
end
-- start language: saved choice > carried over a teleport > Roblox language
do
	local saved
	pcall(function() if isfile and readfile and isfile(I18N.file) then saved = readfile(I18N.file):gsub("%s+", "") end end)
	if not I18N.T[saved or ""] and type(env.PV_LANG) == "string" then saved = env.PV_LANG end
	if not I18N.T[saved or ""] then
		local loc = ""
		pcall(function() loc = tostring(LocalPlayer.LocaleId or "") end)
		if loc == "" then pcall(function() loc = tostring(game:GetService("LocalizationService").RobloxLocaleId or "") end) end
		saved = loc:lower():sub(1, 2) == "es" and "es" or "en"
	end
	I18N.lang = saved
	env.PV_LANG = saved
end
I18N.set = function(lang)
	if not I18N.T[lang] then return end
	I18N.lang = lang
	env.PV_LANG = lang
	pcall(function() if writefile then writefile(I18N.file, lang) end end)
	for _, r in ipairs(I18N.reg) do
		if r[1] and r[1].Parent then r[1].Text = L(r[2]) end
	end
	for _, f in ipairs(I18N.hooks) do pcall(f) end
end
I18N.next = function()
	for i, l in ipairs(I18N.order) do
		if l == I18N.lang then return I18N.order[i % #I18N.order + 1] end
	end
	return "en"
end

-- ------------------------------------------------------------------- helpers
local UNITS = { { 1e18, "Qi" }, { 1e15, "Qa" }, { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } }

local function fmt(n)
	n = tonumber(n) or 0
	for _, u in ipairs(UNITS) do
		if n >= u[1] then
			local s = ("%.2f"):format(n / u[1]):gsub("%.?0+$", "")
			return s .. u[2]
		end
	end
	return ("%d"):format(n)
end

local function formatValue(n)
	n = tonumber(n) or 0
	for _, u in ipairs(UNITS) do
		if n >= u[1] then return ("$%.2f%s"):format(n / u[1], u[2]) end
	end
	return ("$%d"):format(n)
end

-- slider position (0..1) <-> value. 0 at the far left, then 1K .. 1Qa on a log scale.
local function posToValue(p)
	if p < 0.03 then return 0 end
	local v = 10 ^ (3 + ((p - 0.03) / 0.97) * 12)
	return tonumber(("%.3g"):format(v))
end
local function valueToPos(v)
	if v <= 0 then return 0 end
	return 0.03 + 0.97 * ((math.log(v, 10) - 3) / 12)
end

local function timeAgo(born)
	local s = math.max(0, os.clock() - born)
	if s < 60 then return L("ago_s", math.floor(s)) end
	return L("ago_m", math.floor(s / 60))
end

local reqFn = (syn and syn.request) or (http and http.request) or http_request or request

local function tween(obj, t, props, style, dir)
	local tw = TweenService:Create(obj, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

-- Fade helpers. CanvasGroup is unreliable on mobile executors, so instead of
-- GroupTransparency we remember every element's own transparencies and tween those.
local function collect(root)
	local items = {}
	local function add(o)
		if o:IsA("GuiObject") and o.BackgroundTransparency < 1 then
			items[#items + 1] = { o, "BackgroundTransparency", o.BackgroundTransparency }
		end
		if o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox") then
			items[#items + 1] = { o, "TextTransparency", o.TextTransparency }
		end
		if o:IsA("UIStroke") then
			items[#items + 1] = { o, "Transparency", o.Transparency }
		end
		if o:IsA("ImageLabel") or o:IsA("ImageButton") then
			items[#items + 1] = { o, "ImageTransparency", o.ImageTransparency }
		end
	end
	add(root)
	for _, d in ipairs(root:GetDescendants()) do add(d) end
	return items
end

local function setAlpha(items, hidden)
	for _, it in ipairs(items) do it[1][it[2]] = hidden and 1 or it[3] end
end

local function fadeItems(items, t, hidden, style, dir)
	for _, it in ipairs(items) do
		tween(it[1], t, { [it[2]] = hidden and 1 or it[3] }, style, dir)
	end
end

-- ------------------------------------------------------------ picture loader
-- Roblox cannot show web pictures directly, so each one is downloaded once, saved to a
-- small folder and shown through getcustomasset. If the executor lacks any of those
-- functions the cards simply have no picture (everything else still works).
local IMG_DIR   = "PVFinder_img"
local assetFn   = (type(getcustomasset) == "function" and getcustomasset) or (type(getsynasset) == "function" and getsynasset) or nil
local CAN_IMG   = CONFIG.IMAGES and reqFn ~= nil and assetFn ~= nil
	and type(writefile) == "function" and type(isfile) == "function" and type(readfile) == "function"
local imgAsset  = {}   -- url -> asset string, or false when it could not be loaded
local imgBusy   = {}   -- url -> list of callbacks waiting for it

if CAN_IMG and type(makefolder) == "function" then
	pcall(function() if not (isfolder and isfolder(IMG_DIR)) then makefolder(IMG_DIR) end end)
end

local function fetchOne(url)
	if imgAsset[url] ~= nil then return imgAsset[url] end
	local fname = (url:match("([^/]+)$") or "img"):gsub("%?.*$", ""):gsub("[^%w%._%-]", "_")
	local path = IMG_DIR .. "/" .. fname
	local ok, asset = pcall(function()
		if not isfile(path) then
			local res = reqFn({ Url = url, Method = "GET", Timeout = 20 })
			if not (res and res.StatusCode == 200 and type(res.Body) == "string" and res.Body:sub(2, 4) == "PNG") then
				return false
			end
			writefile(path, res.Body)
		end
		return assetFn(path)
	end)
	imgAsset[url] = (ok and asset) or false
	return imgAsset[url]
end

-- urls = list tried in order; cb(asset) runs with the first one that loads (never if none do)
local imgWarned = {}
local function loadImage(urls, cb)
	if not CAN_IMG then return end
	task.spawn(function()
		for _, url in ipairs(urls) do
			local a = fetchOne(url)
			if a then cb(a) return end
		end
		-- nothing worked: say so once per pet, with every address tried, so a bad name is easy to spot
		local key = table.concat(urls, "|")
		if not imgWarned[key] then
			imgWarned[key] = true
			warn("[egg-finder] no picture found, tried: " .. table.concat(urls, "  "))
		end
	end)
end

-- Every picture comes from stealanegg.tools (CONFIG.IMAGE_BASE). The site's file names are not
-- the same for every pet, so several likely names are tried in order and the first one that
-- downloads is used (a name that fails is remembered, so it is never requested twice).
local function imageUrlsFor(petName)
	local name   = tostring(petName or "")
	local under  = (name:gsub("%s+", "_"))
	local mapped = PET_IMAGES[name:lower()]
	local urls, seen = {}, {}
	local function add(file)
		if file and file ~= "" and not seen[file] then
			seen[file] = true
			urls[#urls + 1] = CONFIG.IMAGE_BASE .. file
		end
	end
	local function eggOf(file)
		local e, n = file:gsub("_Pet%.png$", "_Egg.png")
		if n == 0 then e = file:gsub("%.png$", "_Egg.png") end
		return e
	end
	if CONFIG.IMAGE_MODE ~= "pet" then
		if mapped then add(eggOf(mapped)) end
		add(under .. "_Egg.png")
	end
	add(mapped)
	add(under .. "_Pet.png")
	add(under .. ".png")
	return urls
end

-- ------------------------------------------------------------------- state
local wsLive   = false  -- true while the WebSocket is connected
local alerts   = {}     -- newest first
local filters  = { minValue = 0, rarity = "All" }
local joining  = false
local lastId   = 0
local seqCount = 0
local cards    = {}     -- [alert] = { wrap=, card=, sub=, items= }
-- auto join.  on = armed (will join the next egg).  mode = nil | "once" | "farm".
-- farm + not on = WAITING for the next cycle's Secret/Eternal/Divine egg.
-- farmCycle = cycle number of the egg we last joined for (a new cycle must be LATER than this).
local auto       = { on = false, minValue = 0, mode = nil, farmCycle = nil }
-- cycle number of an alert, on the relay's clock when it has one (this device's clock can be off)
auto.cycleOf = function(a)
	if a.cyc then return a.cyc end
	local period = tonumber(CONFIG.CYCLE_SECS) or 300
	local ms = tonumber(a.found) or tonumber(a.ts)
	if ms then return math.floor(ms / 1000 / period) end
	if a.expireUnix then return math.floor(a.expireUnix / period) - 1 end
	return math.floor(os.time() / period)
end
-- seconds left until this alert's cycle ends (same source as isExpired)
auto.secsLeft = function(a)
	if a.expireUnix ~= nil then return a.expireUnix - os.time() end
	if a.expireAt ~= nil then return a.expireAt - os.clock() end
	return math.huge
end
local sessionEnd = nil                            -- shared "eggs disappear" deadline (os.clock)
-- account / login state (a single table on purpose: keeps this script under Lua's 200-locals limit)
local ACC = { session = nil, gen = 0, busy = false, checking = true, device = "", connBad = false }
-- UI effects + minimised state (one table on purpose: keeps this script under Lua's 200-locals limit)
local FX = {
	min = false, unread = 0,
	shine = ColorSequence.new({
		ColorSequenceKeypoint.new(0,   Color3.fromRGB(70, 70, 78)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(1,   Color3.fromRGB(70, 70, 78)),
	}),
}

-- auto join settings survive teleports (file, or passed through queue_on_teleport)
local SETTINGS_FILE = "PVFinder_settings.json"

local function saveSettings()
	if type(writefile) ~= "function" then return end
	pcall(writefile, SETTINGS_FILE, HttpService:JSONEncode({ autoOn = auto.on, autoMode = auto.mode, farmCycle = auto.farmCycle, autoMin = auto.minValue, showMin = filters.minValue, rarity = filters.rarity, sort = filters.sort }))
end

local function loadSettings()
	local fromHop = type(env.EGG_JOIN_SETTINGS) == "table"
	local t = env.EGG_JOIN_SETTINGS
	env.EGG_JOIN_SETTINGS = nil
	if type(t) ~= "table" then
		local ok, d = pcall(function()
			if type(isfile) == "function" and type(readfile) == "function" and isfile(SETTINGS_FILE) then
				return HttpService:JSONDecode(readfile(SETTINGS_FILE))
			end
		end)
		t = (ok and type(d) == "table") and d or nil
	end
	if t then
		auto.on = t.autoOn == true
		auto.mode = (t.autoMode == "once" or t.autoMode == "farm") and t.autoMode or (auto.on and "once" or nil)
		auto.farmCycle = tonumber(t.farmCycle)
		auto.minValue = tonumber(t.autoMin) or 0
		filters.minValue = tonumber(t.showMin) or 0
		if type(t.rarity) == "string" then filters.rarity = t.rarity end
		if t.sort == "value" or t.sort == "newest" then filters.sort = t.sort end
	end
	-- these settings were carried over by a hop: Auto Join turns itself off so it
	-- cannot hop away while you are stealing the egg
	-- ONCE: done after this join (mode cleared). FARM: stays in farm mode but WAITING for the next cycle.
	if fromHop and auto.on then
		auto.on = false
		if auto.mode == "once" then auto.mode = nil end
		saveSettings()
	end
end

-- -------------------------------------------------------------------- UI kit
local function mk(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	if parent then o.Parent = parent end
	return o
end
local function corner(o, r) mk("UICorner", { CornerRadius = UDim.new(0, r) }, o) end
local function stroke(o, c, t) mk("UIStroke", { Color = c, Thickness = t or 1.5 }, o) end

-- black / white / ash palette
local C = {
	panel   = Color3.fromRGB(16, 16, 18),
	titlebar= Color3.fromRGB(9, 9, 10),
	popup   = Color3.fromRGB(22, 22, 25),
	card    = Color3.fromRGB(30, 30, 34),
	box     = Color3.fromRGB(26, 26, 30),
	line    = Color3.fromRGB(70, 70, 77),
	ash     = Color3.fromRGB(140, 140, 148),
	ashLite = Color3.fromRGB(185, 185, 192),
	light   = Color3.fromRGB(228, 228, 231),
	white   = Color3.fromRGB(255, 255, 255),
	black   = Color3.fromRGB(8, 8, 9),
	track   = Color3.fromRGB(52, 52, 58),
	select  = Color3.fromRGB(62, 62, 69),
}

-- the radar this window belongs to (picked by the saved key; Kinzaro when there is none)
FX.RADARS = { kinzaro = "/kinzaro", impact = "/impact", pv = "/pvradar" }
FX.ACC_FILE = "PVRadar_account.json"
FX.radarFor = function(k)
	k = tostring(k or ""):lower()
	if k:sub(1, 7) == "kinzaro" then return "kinzaro" elseif k:sub(1, 6) == "impact" then return "impact" elseif k:sub(1, 2) == "pv" then return "pv" end
	return nil
end
FX.readAcc = function()
	local ok, d = pcall(function() if isfile and readfile and isfile(FX.ACC_FILE) then return HttpService:JSONDecode(readfile(FX.ACC_FILE)) end end)
	return ok and type(d) == "table" and d or nil
end
do
	local a = FX.readAcc()
	FX.radar = (a and FX.RADARS[a.radar]) and a.radar or "kinzaro"
end
FX.hex = function(h)
	if type(h) ~= "string" or not h:match("^#%x%x%x%x%x%x$") then return nil end
	return Color3.fromRGB(tonumber(h:sub(2, 3), 16), tonumber(h:sub(4, 5), 16), tonumber(h:sub(6, 7), 16))
end
FX.mix = function(a, b, t) return a:Lerp(b, t) end
-- the original black window's colours: used when a radar has no Look set on its dashboard
FX.PAL = { "panel", "titlebar", "popup", "card", "box", "line", "ash", "ashLite", "light", "select", "track" }
FX.ORIG = {}
for _, k in ipairs(FX.PAL) do FX.ORIG[k] = C[k] end
FX.KEYS = { "join", "top", "bottom", "tTop", "tBot", "mTop", "mBot" }
-- the radar's Look (worst.homes dashboard): {} when it can't be read
FX.getLook = function(radar)
	if not reqFn then return {} end
	local ok, res = pcall(reqFn, { Url = CONFIG.HUB_HTTP .. (FX.RADARS[radar] or "/kinzaro") .. "/pv/site/look", Method = "GET", Timeout = 8 })
	if ok and type(res) == "table" and tonumber(res.StatusCode or res.status) == 200 then
		local okj, d = pcall(function() return HttpService:JSONDecode(res.Body or res.body or "") end)
		if okj and type(d) == "table" and d.ok then return d end
	end
	return {}
end
-- the window's colours for one Look. No colours set = the original black PV Finder window.
FX.theme = function(look, free)
	if free then look = {} end
	local T = { C = {}, K = {}, look = look }
	local bg, acc = FX.hex(look.bg), FX.hex(look.accent)
	if not (bg or acc or FX.hex(look.line) or FX.hex(look.card)) then
		for _, k in ipairs(FX.PAL) do T.C[k] = FX.ORIG[k] end
		T.K = { join = FX.ORIG.light, top = Color3.fromRGB(26, 26, 30), bottom = Color3.fromRGB(11, 11, 13), tTop = Color3.fromRGB(40, 40, 45),
			tBot = Color3.fromRGB(10, 10, 12), mTop = Color3.fromRGB(34, 34, 38), mBot = Color3.fromRGB(10, 10, 12) }
		T.shine = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(70, 70, 78)), ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(1, Color3.fromRGB(70, 70, 78)) })
	else
		local wall = (tonumber(look.wallV) or 0) > 0
		bg = bg or Color3.fromRGB(5, 5, 14); acc = acc or Color3.fromRGB(33, 39, 196)
		local hi = FX.hex(look.highlight) or Color3.fromRGB(255, 255, 255)
		local line = FX.hex(look.line) or FX.mix(acc, Color3.new(1, 1, 1), 0.25)
		local join = FX.hex(look.join) or acc
		T.C = {
			panel = bg, titlebar = FX.mix(bg, Color3.new(0, 0, 0), 0.4), popup = FX.mix(bg, acc, 0.22),
			card = FX.hex(wall and look.cardP or look.card) or FX.hex(look.card) or FX.mix(bg, acc, 0.25),
			box = FX.hex(wall and look.boxP or look.box) or FX.hex(look.box) or FX.mix(bg, acc, 0.18),
			line = line, ash = FX.mix(Color3.fromRGB(150, 156, 175), hi, 0.15), ashLite = FX.mix(line, Color3.new(1, 1, 1), 0.45),
			light = join, select = acc, track = FX.mix(bg, Color3.new(1, 1, 1), 0.16),
		}
		local top = FX.mix(bg, acc, 0.32)
		T.K = { join = join, top = top, bottom = bg, tTop = FX.mix(bg, acc, 0.45), tBot = FX.mix(bg, Color3.new(0, 0, 0), 0.3), mTop = top, mBot = bg }
		T.shine = ColorSequence.new({ ColorSequenceKeypoint.new(0, line), ColorSequenceKeypoint.new(0.5, hi), ColorSequenceKeypoint.new(1, line) })
	end
	T.title = free and "FREE RADAR" or (type(look.name) == "string" and look.name ~= "") and (look.name:upper() .. " RADAR") or nil
	T.logo = (tonumber(look.logoV) or 0) > 0 and (CONFIG.HUB_HTTP .. (FX.RADARS[FX.radar] or "/kinzaro") .. "/pv/site/gamepic?pic=logo&v=" .. tostring(look.logoV) .. "&f=/" .. tostring(FX.radar) .. "-logo-" .. tostring(look.logoV) .. ".png") or nil
	return T
end
FX.useTheme = function(T)
	FX.T, FX.K, FX.look = T, T.K, T.look
	for _, k in ipairs(FX.PAL) do C[k] = T.C[k] end
	FX.shine = T.shine
	if T.title then CONFIG.TITLE = T.title end
end
-- which theme to start with: a saved key = its radar's Look, no key = the free (black) window
do
	local a = FX.readAcc()
	FX.themeKey = (a and type(a.key) == "string" and a.key ~= "") and FX.radar or "free"
end
FX.useTheme(FX.themeKey == "free" and FX.theme({}, true) or FX.theme(FX.getLook(FX.radar)))
if FX.T.logo then CONFIG.MINI_ICON = FX.T.logo end

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 80, 80)),
	ColorSequenceKeypoint.new(0.20, Color3.fromRGB(255, 190, 60)),
	ColorSequenceKeypoint.new(0.40, Color3.fromRGB(120, 230, 100)),
	ColorSequenceKeypoint.new(0.60, Color3.fromRGB(70, 190, 255)),
	ColorSequenceKeypoint.new(0.80, Color3.fromRGB(150, 110, 255)),
	ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 100, 200)),
})

-- tier badges stay readable in greyscale: brighter = rarer
local TIER_BADGE = {
	Divine  = { bg = Color3.fromRGB(255, 214, 92),  fg = C.black },
	Eternal = { bg = Color3.fromRGB(181, 108, 255), fg = C.white },
	Secret  = { bg = Color3.fromRGB(255, 77, 109),  fg = C.white },
}

local parentGui
do
	local ok, h = pcall(function() return gethui and gethui() end)
	parentGui = (ok and h) or LocalPlayer:WaitForChild("PlayerGui")
end

local gui = mk("ScreenGui", {
	Name = "WorstEggFinder", ResetOnSpawn = false, DisplayOrder = 999, IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, parentGui)

local main = mk("Frame", {
	Size = UDim2.new(0, 336, 0, 476),
	Position = UDim2.new(0.5, -168, 0, 50),
	BackgroundColor3 = Color3.new(1, 1, 1),   -- the gradient below gives the colour
	ClipsDescendants = true,
}, gui)
corner(main, 14)
mk("UIGradient", {
	Rotation = 90,
	Color = ColorSequence.new(FX.K.top, FX.K.bottom),
}, main)
-- thick border with a shine that slowly travels around it
FX.stroke = mk("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 3 }, main)
FX.grad = mk("UIGradient", { Color = FX.shine }, FX.stroke)
local mainScale = mk("UIScale", { Scale = 0.9 }, main)
-- the radar's background picture behind everything (dimmed like the website); none = plain window
FX.setWall = function(look)
	if not FX.wall then
		FX.wall = mk("ImageLabel", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Crop, Image = "", ZIndex = 0 }, main)
		corner(FX.wall, 14)
		FX.wallDim = mk("Frame", { Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 0 }, main)
		corner(FX.wallDim, 14)
	end
	FX.wall.Image = ""
	FX.wallDim.BackgroundTransparency = 1
	local v = tonumber(look.wallV) or 0
	if v <= 0 then return end
	local dim = math.clamp(tonumber(look.dim) or 55, 0, 95) / 100
	loadImage({ CONFIG.HUB_HTTP .. (FX.RADARS[FX.radar] or "/kinzaro") .. "/pv/site/gamepic?pic=wall&v=" .. tostring(v) .. "&f=/" .. tostring(FX.radar) .. "-wall-" .. tostring(v) .. ".png" }, function(asset)
		if FX.wall and FX.wall.Parent and FX.look == look then FX.wall.Image = asset; FX.wallDim.BackgroundTransparency = 1 - dim end
	end)
end
FX.setWall(FX.look)
-- a key for another radar was entered: repaint the window in that radar's Look (cards are rebuilt by the new feed)
FX.retheme = function(want)
	want = want or FX.radar
	local old, new = FX.T, want == "free" and FX.theme({}, true) or FX.theme(FX.getLook(FX.radar))
	FX.themeKey = want
	local swap = {}
	for _, k in ipairs(FX.PAL) do swap[#swap + 1] = { old.C[k], new.C[k] } end
	for _, k in ipairs(FX.KEYS) do swap[#swap + 1] = { old.K[k], new.K[k] } end
	local function map(c)
		for _, p in ipairs(swap) do
			local a = p[1]
			if a and math.abs(a.R - c.R) + math.abs(a.G - c.G) + math.abs(a.B - c.B) < 0.006 then return p[2] end
		end
		return c
	end
	local oldTitle = CONFIG.TITLE
	for _, o in ipairs(gui:GetDescendants()) do
		for _, prop in ipairs({ "BackgroundColor3", "TextColor3", "ImageColor3", "ScrollBarImageColor3", "PlaceholderColor3" }) do
			pcall(function() local c = o[prop]; if c then o[prop] = map(c) end end)
		end
		if o:IsA("UIStroke") then pcall(function() o.Color = map(o.Color) end) end
		if o:IsA("UIGradient") and o ~= FX.grad and o ~= FX.miniGrad and o ~= FX.shimmer then
			pcall(function()
				local ks = {}
				for _, kp in ipairs(o.Color.Keypoints) do ks[#ks + 1] = ColorSequenceKeypoint.new(kp.Time, map(kp.Value)) end
				o.Color = ColorSequence.new(ks)
			end)
		end
		if new.title and o:IsA("TextLabel") and o.Text == oldTitle then o.Text = new.title end
	end
	FX.useTheme(new)
	if FX.grad then FX.grad.Color = FX.shine end
	if FX.miniGrad then FX.miniGrad.Color = FX.shine end
	FX.setWall(new.look)
	if FX.logo then
		FX.logo.Image = ""
		if new.logo then loadImage({ new.logo }, function(asset) if FX.logo and FX.logo.Parent and FX.T == new then FX.logo.Image = asset end end) end
	end
end
-- free <-> key, or a key for another radar: repaint when the wanted theme changes
FX.sync = function()
	local S = ACC.session
	if not S or S.free == nil then return end
	local want = S.free and "free" or FX.radar
	if want ~= FX.themeKey and not FX.busy then
		FX.busy = true
		task.spawn(function() pcall(FX.retheme, want); FX.busy = false; FX.sync() end)
	end
end

-- ------------------------------------------------ remember window position
local POS_FILE = "PVFinder_pos.json"

local function savePos()
	if type(writefile) ~= "function" then return end
	local p = main.Position
	pcall(writefile, POS_FILE, HttpService:JSONEncode({ p.X.Scale, p.X.Offset, p.Y.Scale, p.Y.Offset }))
end

do
	local ok, d = pcall(function()
		if type(isfile) == "function" and type(readfile) == "function" and isfile(POS_FILE) then
			return HttpService:JSONDecode(readfile(POS_FILE))
		end
	end)
	if ok and type(d) == "table" and type(d[1]) == "number" and type(d[2]) == "number"
		and type(d[3]) == "number" and type(d[4]) == "number" then
		local cam = workspace.CurrentCamera
		local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
		local x = d[1] * vp.X + d[2]
		local y = d[3] * vp.Y + d[4]
		-- only restore it if the title bar would still be reachable on this screen
		if x > -250 and x < vp.X - 70 and y > -10 and y < vp.Y - 40 then
			main.Position = UDim2.new(d[1], d[2], d[3], d[4])
		end
	end
end

-- title bar (drag handle)
local title = mk("Frame", { Size = UDim2.new(1, 0, 0, 38), BackgroundColor3 = Color3.new(1, 1, 1) }, main)
corner(title, 14)
mk("UIGradient", { Rotation = 90, Color = ColorSequence.new(FX.K.tTop, FX.K.tBot) }, title)

-- shimmer line under the title
FX.line = mk("Frame", {
	Size = UDim2.new(1, -20, 0, 2), Position = UDim2.new(0, 10, 1, -3), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0,
}, title)
FX.shimmer = mk("UIGradient", {
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.05), NumberSequenceKeypoint.new(1, 1),
	}),
}, FX.line)

local titleX = 12
if CAN_IMG and CONFIG.MINI_ICON ~= "" then
	titleX = 44
	FX.logo = mk("ImageLabel", {
		Size = UDim2.new(0, 28, 0, 28), Position = UDim2.new(0, 10, 0.5, -14), BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit, Image = "",
	}, title)
	loadImage({ CONFIG.MINI_ICON }, function(asset)
		if FX.logo and FX.logo.Parent then FX.logo.Image = asset end
	end)
end
mk("TextLabel", {
	Size = UDim2.new(1, -(titleX + 136), 1, 0), Position = UDim2.new(0, titleX, 0, 0), BackgroundTransparency = 1,
	Text = CONFIG.TITLE, TextColor3 = C.white, Font = Enum.Font.GothamBlack, TextSize = 15,
	TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
}, title)

-- live dot: pulses while connected, goes grey when not
FX.dot = mk("Frame", {
	Size = UDim2.new(0, 9, 0, 9), Position = UDim2.new(1, -90, 0.5, -4), BackgroundColor3 = C.ash,
}, title)
corner(FX.dot, 5)

-- language button: shows the current language, tap to switch (EN -> ES -> EN)
do
	local lb = mk("TextButton", {
		Size = UDim2.new(0, 30, 0, 22), Position = UDim2.new(1, -128, 0.5, -11), BackgroundColor3 = C.card,
		Text = I18N.lang:upper(), TextColor3 = C.white, Font = Enum.Font.GothamBlack, TextSize = 11, AutoButtonColor = false,
	}, title)
	corner(lb, 6)
	stroke(lb, C.line, 1.5)
	lb.MouseButton1Click:Connect(function() I18N.set(I18N.next()) end)
	I18N.hooks[#I18N.hooks + 1] = function() lb.Text = I18N.lang:upper() end
end

local btnMin = mk("TextButton", {
	Size = UDim2.new(0, 28, 0, 26), Position = UDim2.new(1, -70, 0.5, -13), BackgroundColor3 = C.card,
	Text = "-", TextColor3 = C.white, Font = Enum.Font.GothamBold, TextSize = 18,
}, title)
corner(btnMin, 7)
stroke(btnMin, C.line, 1.5)
local btnClose = mk("TextButton", {
	Size = UDim2.new(0, 28, 0, 26), Position = UDim2.new(1, -38, 0.5, -13), BackgroundColor3 = C.line,
	Text = "X", TextColor3 = C.white, Font = Enum.Font.GothamBold, TextSize = 13,
}, title)
corner(btnClose, 7)

-- drag
do
	local dragging, dragStart, startPos
	title.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging, dragStart, startPos = true, i.Position, main.Position
			i.Changed:Connect(function()
				if i.UserInputState == Enum.UserInputState.End then dragging = false savePos() end
			end)
		end
	end)
	UIS.InputChanged:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - dragStart
			main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
end

-- the minimised icon box, pinned above the game's Shop button
do
	local SIZE = tonumber(CONFIG.MINI_SIZE) or 60
	local mini = mk("TextButton", {
		Name = "MiniBox", Size = UDim2.new(0, SIZE, 0, SIZE), AnchorPoint = Vector2.new(0, 1),
		Position = CONFIG.MINI_POS or UDim2.new(0, 14, 0.39, 0), BackgroundColor3 = Color3.new(1, 1, 1),
		Text = "", AutoButtonColor = false, Visible = false,
	}, gui)
	corner(mini, 14)
	mk("UIGradient", { Rotation = 90, Color = ColorSequence.new(FX.K.mTop, FX.K.mBot) }, mini)
	FX.miniScale = mk("UIScale", { Scale = 1 }, mini)
	FX.miniStroke = mk("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 3 }, mini)
	FX.miniGrad = mk("UIGradient", { Color = FX.shine }, FX.miniStroke)

	local fallback = mk("TextLabel", {
		Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = CONFIG.MINI_TEXT or "PV", TextColor3 = C.white,
		Font = Enum.Font.GothamBlack, TextSize = 28,
	}, mini)
	local icon = mk("ImageLabel", {
		Size = UDim2.new(1, -14, 1, -14), Position = UDim2.new(0, 7, 0, 7), BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit, Image = "",
	}, mini)
	if CONFIG.MINI_ICON ~= "" then
		loadImage({ CONFIG.MINI_ICON }, function(asset)
			if icon and icon.Parent then icon.Image = asset; fallback.Visible = false end
		end)
	end

	-- number of new alerts that arrived while minimised
	FX.badge = mk("TextLabel", {
		Size = UDim2.new(0, 22, 0, 22), Position = UDim2.new(1, -15, 0, -7), BackgroundColor3 = C.white,
		Text = "0", TextColor3 = C.black, Font = Enum.Font.GothamBlack, TextSize = 12, Visible = false, ZIndex = 3,
	}, mini)
	corner(FX.badge, 11)
	mk("UIStroke", { Color = C.black, Thickness = 2 }, FX.badge)

	mini.MouseButton1Click:Connect(function() FX.restore() end)
	FX.mini = mini
end

local body = mk("Frame", { Size = UDim2.new(1, 0, 1, -38), Position = UDim2.new(0, 0, 0, 38), BackgroundTransparency = 1 }, main)

-- row 1: MIN JOIN (slider) | AUTO JOIN (toggle)
local autoRow = mk("Frame", { Size = UDim2.new(1, -16, 0, 52), Position = UDim2.new(0, 8, 0, 8), BackgroundTransparency = 1 }, body)
mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, autoRow)

-- row 2: SHOW MIN VALUE | RARITY | STATUS
local statRow = mk("Frame", { Size = UDim2.new(1, -16, 0, 52), Position = UDim2.new(0, 8, 0, 66), BackgroundTransparency = 1 }, body)
mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, statRow)

local function statBox(parent, cols, order, key)
	local box = mk("Frame", { Size = UDim2.new(1 / cols, cols == 3 and -3 or -2, 1, 0), BackgroundColor3 = C.box, LayoutOrder = order }, parent)
	corner(box, 9)
	local bs = mk("UIStroke", { Color = C.line, Thickness = 2 }, box)
	local head = mk("TextLabel", {
		Name = "Head", Size = UDim2.new(1, 0, 0, 14), Position = UDim2.new(0, 0, 0, 5), BackgroundTransparency = 1,
		Text = "", TextColor3 = C.ash, Font = Enum.Font.GothamBold, TextSize = 9,
	}, box)
	I18N.bind(head, key)
	local btn = mk("TextButton", {
		Size = UDim2.new(1, -4, 0, 26), Position = UDim2.new(0, 2, 0, 21), BackgroundTransparency = 1,
		Text = "", TextColor3 = C.white, Font = Enum.Font.GothamBlack, TextSize = 16, AutoButtonColor = false,
	}, box)
	-- hover: the border lights up
	btn.MouseEnter:Connect(function() tween(bs, 0.15, { Color = C.ashLite }) end)
	btn.MouseLeave:Connect(function() tween(bs, 0.2, { Color = C.line }) end)
	return btn, box
end

local minJoinVal         = statBox(autoRow, 2, 1, "minjoin")
local autoVal, autoBox   = statBox(autoRow, 2, 2, "autojoin")
local minVal             = statBox(statRow, 3, 1, "showmin")
local rarityVal          = statBox(statRow, 3, 2, "rarity")
local hubVal, hubBox = statBox(statRow, 3, 3, "status")
minJoinVal.Text, autoVal.Text = "0", "OFF"
autoVal.TextColor3 = C.ash
minVal.Text, rarityVal.Text, hubVal.Text = "0", L("r_all"), "..."

-- SERVER KIND: Whitelist = the normal game, Blacklist = the place the game sends blacklisted accounts to.
-- Every server is always listed for everyone (no filter). The kind is only shown as a word on each card.
ACC.PLACE_WL, ACC.PLACE_BL = "107778070777162", "80978566387592"
ACC.srvOf = function(a)
	local p = tostring(a and a.placeId or "")
	if p == ACC.PLACE_BL then return "Blacklist" end
	if p == ACC.PLACE_WL then return "Whitelist" end
	return "Other"
end
ACC.meBlack = tostring(game.PlaceId) == ACC.PLACE_BL   -- blacklisted players can't join Whitelist servers

-- STATUS box: shows "Login" until a key is accepted, then the TIME LEFT on that key
ACC.fmtLeft = function(sec)
	sec = math.max(0, math.floor(sec))
	local d, h, m = math.floor(sec / 86400), math.floor(sec % 86400 / 3600), math.floor(sec % 3600 / 60)
	if d > 0 then return d .. "d " .. h .. "h" end
	if h > 0 then return h .. "h " .. m .. "m" end
	return m .. "m " .. (sec % 60) .. "s"
end
ACC.refreshStatus = function()
	local lbl = hubBox:FindFirstChild("Head")
	if not ACC.session then
		if lbl then lbl.Text = L("status") end
		hubVal.Text = ACC.checking and "..." or L("retry")
		hubVal.TextColor3 = C.white
		return
	end
	local fs = ACC.session.free and ACC.session.fs
	if fs and (fs.seat or tonumber(fs.pos)) then   -- v14 free system
		if lbl then lbl.Text = fs.seat and L("yourturn") or L("inline") end
		if fs.seat then
			local left = math.max(0, math.ceil(((tonumber(fs.turnEnd) or 0) - ACC.nowMs()) / 1000))
			hubVal.Text = (tonumber(fs.waiting) or 0) > 0 and (math.floor(left / 60) .. ":" .. string.format("%02d", left % 60)) or L("free")
		else
			hubVal.Text = "#" .. tostring(fs.pos)
		end
		hubVal.TextColor3 = ACC.connBad and C.ash or C.white
		return
	end
	if ACC.session.free then
		if lbl then lbl.Text = L("status") end
		hubVal.Text = L("free")   -- free version: whitelist on Discord for full access
		hubVal.TextColor3 = ACC.connBad and C.ash or C.white
		return
	end
	if lbl then lbl.Text = L("timeleft") end
	hubVal.Text = ACC.session.unlimited and L("unlimited") or ACC.fmtLeft(ACC.session.expireClock - os.clock())
	hubVal.TextColor3 = ACC.connBad and C.ash or C.white
end

I18N.bind(mk("TextLabel", {
	Size = UDim2.new(1, -16, 0, 16), Position = UDim2.new(0, 8, 0, 122), BackgroundTransparency = 1,
	Text = "", TextColor3 = C.ash, Font = Enum.Font.Gotham, TextSize = 10,
}, body), "hint")

local list = mk("ScrollingFrame", {
	Size = UDim2.new(1, -16, 1, -150), Position = UDim2.new(0, 8, 0, 142), BackgroundTransparency = 1,
	BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = C.ash, CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, body)
mk("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, list)

local emptyLabel = mk("TextLabel", {
	Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, Text = L("e_waiting"), LayoutOrder = 1000000,
	TextColor3 = C.ash, Font = Enum.Font.Gotham, TextSize = 12,
}, list)

-- ------------------------------------------------------------- popup system
-- a transparent blocker under the popups: tapping anywhere else closes them
local openPopup = nil
local blocker = mk("TextButton", {
	Size = UDim2.new(1, 0, 1, -120), Position = UDim2.new(0, 0, 0, 120), BackgroundTransparency = 1,
	Text = "", AutoButtonColor = false, Visible = false, ZIndex = 10,
}, body)

local function hidePopup(p)
	if not p then return end
	if openPopup == p then
		openPopup = nil
		blocker.Visible = false
	end
	fadeItems(p.items, 0.15, true, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	tween(p.frame, 0.15, { Position = p.pos + UDim2.new(0, 0, 0, -10) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.delay(0.17, function()
		if openPopup ~= p then p.frame.Visible = false end
	end)
end

local function showPopup(p)
	if openPopup == p then return hidePopup(p) end   -- tap again = close
	if openPopup then hidePopup(openPopup) end
	openPopup = p
	blocker.Visible = true
	p.frame.Visible = true
	setAlpha(p.items, true)
	p.frame.Position = p.pos + UDim2.new(0, 0, 0, -10)
	fadeItems(p.items, 0.2, false)
	tween(p.frame, 0.22, { Position = p.pos }, Enum.EasingStyle.Back)
end

blocker.MouseButton1Click:Connect(function() hidePopup(openPopup) end)

-- ----------------------------------------------------------- value sliders
local POPUP_Y = 122   -- popups open just under the second row

-- onValue(v)  every time the value changes (also while dragging)
-- onLive()    while dragging, throttled      onDone()  when the finger lets go
local function makeSlider(titleKey, onValue, onLive, onDone)
	local frame = mk("Frame", {
		Size = UDim2.new(1, -16, 0, 98), Position = UDim2.new(0, 8, 0, POPUP_Y), BackgroundColor3 = C.popup,
		Visible = false, ZIndex = 20,
	}, body)
	corner(frame, 10)
	stroke(frame, C.ash, 2)
	local pop = { frame = frame, pos = UDim2.new(0, 8, 0, POPUP_Y) }

	I18N.bind(mk("TextLabel", {
		Size = UDim2.new(0.5, 0, 0, 20), Position = UDim2.new(0, 12, 0, 8), BackgroundTransparency = 1,
		Text = "", TextColor3 = C.ash, Font = Enum.Font.GothamBold, TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, frame), titleKey)
	local valueLabel = mk("TextLabel", {
		Size = UDim2.new(0.5, -12, 0, 20), Position = UDim2.new(0.5, 0, 0, 8), BackgroundTransparency = 1,
		Text = "0", TextColor3 = C.white, Font = Enum.Font.GothamBlack, TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Right,
	}, frame)

	local area = mk("Frame", { Size = UDim2.new(1, -28, 0, 44), Position = UDim2.new(0, 14, 0, 38), BackgroundTransparency = 1 }, frame)
	local track = mk("Frame", { Size = UDim2.new(1, 0, 0, 8), Position = UDim2.new(0, 0, 0, 8), BackgroundColor3 = C.track }, area)
	corner(track, 4)
	local fill = mk("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = C.ashLite }, track)
	corner(fill, 4)

	for _, t in ipairs({ { "0", 0, 0 }, { "M", valueToPos(1e6), 0.5 }, { "B", valueToPos(1e9), 0.5 }, { "T", valueToPos(1e12), 0.5 }, { "Qa", 1, 1 } }) do
		mk("TextLabel", {
			Size = UDim2.new(0, 24, 0, 14), Position = UDim2.new(t[2], 0, 0, 26), AnchorPoint = Vector2.new(t[3], 0),
			BackgroundTransparency = 1, Text = t[1], TextColor3 = C.ash,
			Font = Enum.Font.GothamBold, TextSize = 10,
		}, area)
	end

	local knob = mk("Frame", {
		Size = UDim2.new(0, 22, 0, 22), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0, 12),
		BackgroundColor3 = C.white,
	}, area)
	corner(knob, 11)
	stroke(knob, C.ash, 3)
	pop.items = collect(frame)

	local pos = 0
	local function setPos(p)
		pos = math.clamp(p, 0, 1)
		knob.Position = UDim2.new(pos, 0, 0, 12)
		fill.Size = UDim2.new(pos, 0, 1, 0)
		local v = posToValue(pos)
		valueLabel.Text = fmt(v) .. "/s"
		onValue(v)
	end

	local dragging, lastLive = false, 0
	local function fromInput(i)
		local w = area.AbsoluteSize.X
		if w <= 0 then return end
		setPos((i.Position.X - area.AbsolutePosition.X) / w)
		-- act WHILE dragging (throttled so phones don't lag)
		if onLive and os.clock() - lastLive > 0.06 then
			lastLive = os.clock()
			onLive()
		end
	end
	area.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			fromInput(i)
		end
	end)
	UIS.InputChanged:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			fromInput(i)
		end
	end)
	UIS.InputEnded:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			onValue(posToValue(pos))
			if onDone then onDone() end
		end
	end)

	return pop, setPos
end

local function syncNow()
	if env.EGG_HUB_SYNC then env.EGG_HUB_SYNC() end
end

-- SHOW MIN VALUE: which cards are listed
local sliderPop, setShowSlider = makeSlider("sl_show", function(v)
	filters.minValue = v
	minVal.Text = fmt(v)
end, syncNow, function() syncNow(); saveSettings() end)

-- MIN JOIN: how valuable an egg must be before AUTO JOIN takes it
local joinPop, setJoinSlider = makeSlider("sl_join", function(v)
	auto.minValue = v
	minJoinVal.Text = fmt(v)
end, nil, saveSettings)

-- ----------------------------------------------------------- RARITY dropdown
-- one table (not many locals) so the script stays under Lua's 200-locals limit
local RARITY = {
	row = 28,        -- height of one dropdown row
	visible = 4,     -- rows shown before scrolling: All, Rare, Divine, Eternal
	top = { Secret = true, Eternal = true, Divine = true },   -- what the "Rare (S/E/D)" option means
	options = {
		{ id = "All",       label = "All",          short = "All" },
		{ id = "RareTop",   label = "Rare (S/E/D)", short = "S/E/D" },   -- Secret, Eternal, Divine only
		{ id = "Divine",    label = "Divine",       short = "Divine" },
		{ id = "Eternal",   label = "Eternal",      short = "Eternal" },
		{ id = "Secret",    label = "Secret",       short = "Secret" },
		{ id = "Cosmic",    label = "Cosmic",       short = "Cosmic" },
		{ id = "Mythic",    label = "Mythic",       short = "Mythic" },
		{ id = "Legendary", label = "Legendary",    short = "Legendary" },
		{ id = "Epic",      label = "Epic",         short = "Epic" },
		{ id = "Rare",      label = "Rare",         short = "Rare" },
		{ id = "Uncommon",  label = "Uncommon",     short = "Uncommon" },
		{ id = "Common",    label = "Common",       short = "Common" },
	},
}

RARITY.lab = function(o)
	if o.id == "All" then return L("r_all") elseif o.id == "RareTop" then return L("r_top") end
	return o.label
end
RARITY.short = function(o) return o.id == "All" and L("r_all") or o.short end

local dropFrame = mk("Frame", {
	Size = UDim2.new(1 / 3, 12, 0, 8 + RARITY.visible * RARITY.row), Position = UDim2.new(1 / 3, 4, 0, 122), BackgroundColor3 = C.popup,
	Visible = false, ZIndex = 20,
}, body)
corner(dropFrame, 10)
stroke(dropFrame, C.ash, 2)
local dropPop = { frame = dropFrame, pos = UDim2.new(1 / 3, 4, 0, 122) }

-- the list scrolls: only the first rows show until you drag/scroll down
local dropScroll = mk("ScrollingFrame", {
	Size = UDim2.new(1, -8, 1, -8), Position = UDim2.new(0, 4, 0, 4), BackgroundTransparency = 1,
	BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = C.ash,
	CanvasSize = UDim2.new(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollingDirection = Enum.ScrollingDirection.Y,
}, dropFrame)
mk("UIListLayout", { Padding = UDim.new(0, RARITY.row - 26), SortOrder = Enum.SortOrder.LayoutOrder }, dropScroll)

local optButtons = {}
local syncCards  -- forward declaration

local function setRarity(id)
	filters.rarity = id
	saveSettings()
	for _, o in ipairs(RARITY.options) do
		if o.id == id then rarityVal.Text = RARITY.short(o) end
	end
	for k, b in pairs(optButtons) do
		b.BackgroundColor3 = (k == id) and C.select or C.card
	end
	hidePopup(dropPop)
	syncCards()
end

for i, o in ipairs(RARITY.options) do
	local b = mk("TextButton", {
		Size = UDim2.new(1, -6, 0, 26), LayoutOrder = i,
		BackgroundColor3 = (o.id == "All") and C.select or C.card,
		Text = RARITY.lab(o), TextColor3 = C.white, Font = Enum.Font.GothamBlack, TextSize = 12,
	}, dropScroll)
	corner(b, 6)
	optButtons[o.id] = b
	b.MouseButton1Click:Connect(function() setRarity(o.id) end)
end
dropPop.items = collect(dropFrame)

-- SORT toggle inside the SHOW MIN VALUE popup: strongest eggs first, or newest first
local sortBtn = mk("TextButton", {
	Size = UDim2.new(1, -28, 0, 28), Position = UDim2.new(0, 14, 0, 90), BackgroundColor3 = C.select,
	Text = "", TextColor3 = C.white, Font = Enum.Font.GothamBlack, TextSize = 12, ZIndex = 21,
}, sliderPop.frame)
corner(sortBtn, 7)
sliderPop.frame.Size = UDim2.new(1, -16, 0, 130)
local function refreshSortUI()
	sortBtn.Text = ((filters.sort or CONFIG.SORT) == "newest") and L("sort_new") or L("sort_val")
end
sortBtn.MouseButton1Click:Connect(function()
	filters.sort = ((filters.sort or CONFIG.SORT) == "newest") and "value" or "newest"
	refreshSortUI()
	saveSettings()
	syncCards()
end)
sliderPop.items = collect(sliderPop.frame)
refreshSortUI()

minVal.MouseButton1Click:Connect(function() showPopup(sliderPop) end)
minJoinVal.MouseButton1Click:Connect(function() showPopup(joinPop) end)
rarityVal.MouseButton1Click:Connect(function() showPopup(dropPop) end)

-- AUTO JOIN box: OFF / ONCE / FARM / WAIT (farm is waiting for the next cycle's S/E/D egg)
-- auto join is for whitelisted (key) users only
auto.keyed = function() return ACC.session ~= nil and ACC.session.free == false end
local function refreshAutoUI(animate)
	if not auto.keyed() then   -- free (or still checking): locked, the saved mode waits until you are whitelisted
		autoVal.Text = L("a_keyonly")
		autoBox.BackgroundColor3 = C.box
		autoVal.TextColor3 = C.ash
		return
	end
	local on, farm = auto.on, auto.mode == "farm"
	autoVal.Text = on and (farm and L("a_farm") or L("a_once")) or (farm and L("a_wait") or L("a_off"))
	local box  = on and C.select or C.box
	local text = on and C.white or (farm and C.ashLite or C.ash)
	if animate then
		tween(autoBox, 0.22, { BackgroundColor3 = box })
		tween(autoVal, 0.22, { TextColor3 = text })
	else
		autoBox.BackgroundColor3 = box
		autoVal.TextColor3 = text
	end
	if auto.ui then   -- highlight the chosen mode inside the popup
		auto.ui.once.BackgroundColor3 = (auto.mode == "once") and C.select or C.card
		auto.ui.farm.BackgroundColor3 = (auto.mode == "farm") and C.select or C.card
	end
end

-- AUTO JOIN popup (same slide/fade animation as the other popups): pick a mode
--   JOIN ONCE : joins one egg, turns itself off and stays off
--   JOIN FARM : joins one egg, turns off while you steal, then arms itself again when the NEXT cycle's
--               Secret / Eternal / Divine egg shows up (that egg does not need to reach MIN JOIN to re-arm;
--               an egg still has to reach MIN JOIN to actually be joined)
do
	local frame = mk("Frame", {
		Size = UDim2.new(1, -16, 0, 158), Position = UDim2.new(0, 8, 0, POPUP_Y), BackgroundColor3 = C.popup,
		Visible = false, ZIndex = 20,
	}, body)
	corner(frame, 10)
	stroke(frame, C.ash, 2)
	auto.pop = { frame = frame, pos = UDim2.new(0, 8, 0, POPUP_Y) }

	mk("TextLabel", {
		Size = UDim2.new(1, -24, 0, 18), Position = UDim2.new(0, 12, 0, 8), BackgroundTransparency = 1,
		Text = L("a_title"), TextColor3 = C.ashLite, Font = Enum.Font.GothamBold, TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 21,
	}, frame)

	local function modeButton(x, titleKey, descKey)
		local b = I18N.bind(mk("TextButton", {
			Size = UDim2.new(0.5, -17, 0, 38), Position = UDim2.new(x, x == 0 and 12 or 5, 0, 32), BackgroundColor3 = C.card,
			Text = "", TextColor3 = C.white, Font = Enum.Font.GothamBlack, TextSize = 15, ZIndex = 21,
		}, frame), titleKey)
		corner(b, 8)
		I18N.bind(mk("TextLabel", {
			Size = UDim2.new(0.5, -17, 0, 46), Position = UDim2.new(x, x == 0 and 12 or 5, 0, 74), BackgroundTransparency = 1,
			Text = "", TextColor3 = C.light, Font = Enum.Font.GothamMedium, TextSize = 12, TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 21,
		}, frame), descKey)
		return b
	end
	local onceBtn = modeButton(0,   "a_oncebtn", "a_oncedesc")
	local farmBtn = modeButton(0.5, "a_farmbtn", "a_farmdesc")
	local offBtn = mk("TextButton", {
		Size = UDim2.new(1, -24, 0, 28), Position = UDim2.new(0, 12, 0, 124), BackgroundColor3 = C.card,
		Text = L("a_offbtn"), TextColor3 = C.ashLite, Font = Enum.Font.GothamBlack, TextSize = 13, ZIndex = 21,
	}, frame)
	corner(offBtn, 7)
	auto.ui = { once = onceBtn, farm = farmBtn, off = offBtn, frame = frame }
	auto.pop.items = collect(frame)

	local function pick(mode)
		if mode then
			auto.mode, auto.on = mode, true
			auto.farmCycle = nil
		else
			auto.mode, auto.on, auto.farmCycle = nil, false, nil
		end
		refreshAutoUI(true)
		saveSettings()
		hidePopup(auto.pop)
	end
	onceBtn.MouseButton1Click:Connect(function() pick("once") end)
	farmBtn.MouseButton1Click:Connect(function() pick("farm") end)
	offBtn.MouseButton1Click:Connect(function() pick(nil) end)
end
autoVal.MouseButton1Click:Connect(function()
	if not auto.keyed() then   -- free: say why instead of opening the menu
		autoVal.Text = L("a_whitelist")
		task.delay(1.5, function() refreshAutoUI(false) end)
		return
	end
	showPopup(auto.pop)
end)

-- restore the saved auto join settings (they survive teleports)
loadSettings()
setJoinSlider(valueToPos(auto.minValue))
setShowSlider(valueToPos(filters.minValue))   -- SHOW MIN VALUE keeps its value after re-execute
refreshSortUI()
-- RARITY keeps its choice too (UI only here; the list itself is built right after startup)
do
	local known = false
	for _, o in ipairs(RARITY.options) do
		if o.id == filters.rarity then known = true; rarityVal.Text = RARITY.short(o) end
	end
	if not known then filters.rarity = "All"; rarityVal.Text = L("r_all") end
	for k, b in pairs(optButtons) do b.BackgroundColor3 = (k == filters.rarity) and C.select or C.card end
end
refreshAutoUI(false)

-- ------------------------------------------------------------------ logic
local function setHub(text, bright)
	ACC.connBad = (text == "RECONNECT" or text == "OFFLINE")
	ACC.refreshStatus()
end

-- true once the shared "eggs disappear" deadline of this alert's session has passed
local function isExpired(a)
	if a.expireUnix ~= nil then
		return os.time() >= a.expireUnix   -- cycle sync: the wall-clock boundary has passed
	end
	return a.expireAt ~= nil and os.clock() >= a.expireAt
end

local function styleExpired(e)
	e.expired = true
	e.join.BackgroundColor3 = C.track
	e.join.TextColor3 = C.ash
	e.join.AutoButtonColor = false
	e.join.Active = false
	if e.img then e.img.ImageColor3 = Color3.fromRGB(95, 95, 100) end
end

-- ROBBED: the egg was taken (or hatched) before its cycle ended. The card stays, with a red "Robbed" button.
local function styleRobbed(e)
	e.robbed = true
	e.join.Text = L("robbed")
	e.join.BackgroundColor3 = C.track
	e.join.TextColor3 = Color3.fromRGB(255, 70, 70)
	e.join.TextSize = 14
	e.join.AutoButtonColor = false
	e.join.Active = false
end

local function passes(a)
	if (a.valueNum or 0) < filters.minValue then return false end
	if auto.hereOk and not auto.hereOk(a) then return false end   -- pet is not in YOUR server this cycle
	local r = filters.rarity
	if r == "RareTop" then
		if not RARITY.top[a.tier] then return false end
	elseif r ~= "All" and a.tier ~= r then
		return false
	end
	return true
end

-- ------------------------------------------------------- EGG IN SERVER box
-- Top-middle box for the server you joined from a card: a tick while that egg is
-- still in the server, a cross once it is gone.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TARGET_FILE = "PVFinder_target.json"

-- other names the game uses for the same egg (all normalised)
local ALIAS = {
	starryfox = { "cosmicfox" }, cosmicfox = { "starryfox" },
	celestialsunlion = { "cosmiclion" }, cosmiclion = { "celestialsunlion" },
	gorillastein = { "abominationkong", "frankensteinkongegg" },
	abominationkong = { "gorillastein", "frankensteinkongegg" },
	frankensteinkongegg = { "gorillastein", "abominationkong" },
	werewolf = { "dreadwolf" }, dreadwolf = { "werewolf" },
}

local function sameEgg(a, b)
	if a == "" or b == "" then return false end
	if a == b then return true end
	for _, x in ipairs(ALIAS[a] or {}) do
		if x == b then return true end
	end
	return false
end

local target = nil      -- { egg =, jobId =, tier = } of the server we are standing in
-- the "Egg in Server" box at the top of the screen was removed
local function startMonitor() end

-- remember which egg we are joining for, so the next server can show the box
local function saveTarget(a)
	if type(writefile) == "function" then
		pcall(writefile, TARGET_FILE, HttpService:JSONEncode({ egg = a.egg, jobId = a.jobId, tier = a.tier }))
	end
end

local function readTarget()
	local t = env.EGG_JOIN_TARGET
	env.EGG_JOIN_TARGET = nil
	if type(t) == "table" then return t end
	local ok, d = pcall(function()
		if type(isfile) == "function" and type(readfile) == "function" and isfile(TARGET_FILE) then
			return HttpService:JSONDecode(readfile(TARGET_FILE))
		end
	end)
	if ok and type(d) == "table" then return d end
	return nil
end

local function joinServer(a)
	if joining or stopped then return end
	if ACC.meBlack and ACC.srvOf(a) == "Whitelist" then   -- the game would refuse it anyway
		ACC.banner("blocked", { hideAfter = 5, back = true })
		return
	end
	if a.jobId == game.JobId then
		setHub("HERE", false)
		target = { egg = a.egg, jobId = a.jobId, tier = a.tier }
		saveTarget(a)
		startMonitor()
		return
	end
	saveTarget(a)
	if auto.mode == "farm" then auto.farmCycle = math.max(auto.farmCycle or 0, auto.cycleOf(a)) end
	do
		local via = ACC.via or "game"
		ACC.via = nil
		if a.id then task.spawn(function() ACC.call("POST", "/pv/site/join", { id = a.id, via = via }, ACC.token) end) end
	end
	joining = true
	setHub("JOINING", true)

	local q = queue_on_teleport or queueonteleport
	-- the link is passed along through every hop, so it keeps working even if the hosted copy has SCRIPT_URL empty
	local reloadUrl = (CONFIG.SCRIPT_URL ~= "" and CONFIG.SCRIPT_URL) or (type(env.EGG_SCRIPT_URL) == "string" and env.EGG_SCRIPT_URL) or ""
	if q and reloadUrl ~= "" then
		local tjson = HttpService:JSONEncode({ egg = a.egg, jobId = a.jobId, tier = a.tier })
		local sjson = HttpService:JSONEncode({ autoOn = auto.on, autoMode = auto.mode, farmCycle = auto.farmCycle, autoMin = auto.minValue, showMin = filters.minValue, rarity = filters.rarity, sort = filters.sort })
		pcall(q, ('getgenv().EGG_SCRIPT_URL="%s"; getgenv().EGG_HUB_RUNNING=nil; getgenv().EGG_JOIN_TARGET=game:GetService("HttpService"):JSONDecode([==[%s]==]); getgenv().EGG_JOIN_SETTINGS=game:GetService("HttpService"):JSONDecode([==[%s]==]); loadstring(game:HttpGet("%s"))()'):format(reloadUrl, tjson, sjson, reloadUrl))
	end

	local ok, err = pcall(function()
		TeleportService:TeleportToPlaceInstance(tonumber(a.placeId), a.jobId, LocalPlayer)
	end)
	if not ok then
		warn("[egg-finder] teleport error: " .. tostring(err))
		joining = false
		setHub("FAILED", false)
	end
	task.delay(12, function() joining = false end)
end

TeleportService.TeleportInitFailed:Connect(function(_, result, msg)
	joining = false
	setHub("FAILED", false)
	warn("[egg-finder] join failed: " .. tostring(result) .. " " .. tostring(msg))
end)

-- AUTO JOIN: take a brand-new alert that is still alive, passes the list filters and
-- is worth at least MIN JOIN. Alerts that were already waiting when we connected
-- are never auto-joined.
local autoDone = {}
-- MY SERVER FILTER: every 2s read the eggs spawned in the server you are standing in. Their pets are
-- this cycle's pets, so an alert for a pet that is NOT in your server is a leftover from the last
-- cycle and is hidden (and never auto-joined). While your server has no eggs loaded yet, nothing is hidden.
do
	-- names = every pet seen in ANY server you stood in during THIS cycle. A pet is kept once seen,
	-- so an egg that gets stolen (or a hop to a server where it already was stolen) does not hide
	-- that pet's alerts. Saved to a file so it survives hops; wiped when a new cycle starts.
	local HERE_FILE = "PVFinder_here.json"
	local here = { names = {}, count = 0, sig = "", cycle = nil }
	local function nowCycle() return math.floor(os.time() / (tonumber(CONFIG.CYCLE_SECS) or 300)) end
	pcall(function()
		if type(isfile) == "function" and type(readfile) == "function" and isfile(HERE_FILE) then
			local d = HttpService:JSONDecode(readfile(HERE_FILE))
			if type(d) == "table" and d.cycle == nowCycle() and type(d.names) == "table" then
				here.cycle = d.cycle
				for _, n in ipairs(d.names) do here.names[n] = true here.count = here.count + 1 end
			end
		end
	end)
	local assetsMod, eggMod
	local function strip(n) return (n:gsub("egg$", "")) end
	local function add(set, v)
		if v == nil then return end
		local n = norm(v)
		if n ~= "" then set[n] = true set[strip(n)] = true end
	end
	local function readHere()
		if not assetsMod or not eggMod then
			local data   = ReplicatedStorage:FindFirstChild("Data")
			local client = ReplicatedStorage:FindFirstChild("Client")
			if not (data and client and data:FindFirstChild("Assets") and client:FindFirstChild("EggState")) then return end
			local okA, A = pcall(require, data.Assets)
			local okE, E = pcall(require, client.EggState)
			if not (okA and okE and type(A) == "table" and type(E) == "table") then return end
			assetsMod, eggMod = A, E
		end
		local ok, d = pcall(eggMod.ReadFieldEggs)
		if not ok or type(d) ~= "table" or type(d.Records) ~= "table" then return end
		local cyc = nowCycle()
		if here.cycle ~= cyc then   -- new cycle: start fresh
			here.cycle = cyc here.names = {} here.count = 0 here.sig = ""
			if type(env.EGG_HUB_SYNC) == "function" then pcall(env.EGG_HUB_SYNC) end
		end
		-- first seconds of a cycle: last cycle's eggs may still be on the map, so don't learn from them yet
		local into = os.time() % (tonumber(CONFIG.CYCLE_SECS) or 300)
		if into < (tonumber(CONFIG.MY_SERVER_SETTLE) or 10) then return end
		local set, count = here.names, here.count
		local dir = assetsMod.Directory
		for _, rec in pairs(d.Records) do
			-- only eggs still ON THE MAP (Slot / Dropped), like the hopper. A pet is never forgotten
			-- once seen this cycle, so an egg stolen while you are here still counts.
			local st = type(rec) == "table" and rec.State ~= nil and tostring(rec.State) or nil
			if type(rec) == "table" and (st == nil or st == "Slot" or st == "Dropped") then
				local cfg = dir and dir[rec.AssetCategory]
				add(set, rec.AssetCategory)
				if type(cfg) == "table" then add(set, cfg.DisplayName) add(set, cfg._id) end
				count = count + 1
			end
		end
		local keys = {}
		for k in pairs(set) do keys[#keys + 1] = k end
		table.sort(keys)
		local sig = table.concat(keys, ",")
		here.names, here.count = set, count
		if sig ~= here.sig then               -- your server's pets changed: redraw the list
			here.sig = sig
			if type(writefile) == "function" then
				pcall(writefile, HERE_FILE, HttpService:JSONEncode({ cycle = cyc, names = keys }))
			end
			if type(env.EGG_HUB_SYNC) == "function" then pcall(env.EGG_HUB_SYNC) end
		end
	end
	auto.hereOk = function(a)
		if not CONFIG.MY_SERVER_FILTER or here.count == 0 then return true end
		local n = norm(a.egg)
		if here.names[n] or here.names[strip(n)] then return true end
		for k in pairs(here.names) do
			if sameEgg(n, k) or sameEgg(strip(n), k) then return true end
		end
		return false
	end
	task.spawn(function()
		while not stopped do
			pcall(readHere)
			task.wait(2)
		end
	end)
end

local function tryAutoJoin(a)
	if not auto.on or joining or stopped or not auto.keyed() then return end
	if not a or a.robbed or isExpired(a) or autoDone[a.jobId] then return end
	if a.jobId == game.JobId then return end
	if auto.secsLeft(a) < (tonumber(CONFIG.JOIN_CUTOFF) or 20) then return end   -- too late to steal anything
	if (a.valueNum or 0) < auto.minValue then return end
	if not passes(a) then return end
	if ACC.meBlack and ACC.srvOf(a) == "Whitelist" then return end   -- can't join it: never auto-join
	autoDone[a.jobId] = true
	ACC.via = "auto"
	joinServer(a)
end

-- FARM re-arm: every alert that is added (live OR history) passes through here. While farm is WAITING,
-- a Secret / Eternal / Divine egg from a LATER cycle than the one we joined for switches auto join back on.
-- MIN JOIN and the list filters are ignored on purpose; they still apply to the actual join.
auto.observe = function(a)
	if auto.mode ~= "farm" or auto.on or stopped or not auto.keyed() then return end
	if not RARITY.top[a.tier] or isExpired(a) then return end
	if auto.farmCycle and auto.cycleOf(a) <= auto.farmCycle then return end
	auto.on = true
	saveSettings()
	refreshAutoUI(true)
end

local function valueText(a)
	return ('<font color="%s">%s/s</font>'):format(a._valHex or "#FFFFFF", formatValue(a.valueNum))
end

-- ------------------------------------------------------------ shiny card themes
-- Gold / Silver / Rainbow cards are painted all over with a metallic gradient, get a
-- glossy top, a light sweep that glides across, and a pulsing glowing border.
-- Text on these cards is dark so it stays readable on the bright background.
local function seq(list)
	local k = {}
	for i, v in ipairs(list) do k[i] = ColorSequenceKeypoint.new(v[1], Color3.fromRGB(v[2], v[3], v[4])) end
	return ColorSequence.new(k)
end
local THEMES = {
	golden = {
		bg = seq({ { 0, 255, 242, 168 }, { 0.30, 255, 204, 48 }, { 0.62, 232, 166, 18 }, { 1, 255, 226, 104 } }),
		glow = Color3.fromRGB(255, 218, 70),
		text = Color3.fromRGB(36, 24, 0), sub = Color3.fromRGB(64, 44, 0), valHex = "#241800",
		chipText = Color3.fromRGB(255, 218, 70),
	},
	silver = {
		bg = seq({ { 0, 255, 255, 255 }, { 0.30, 214, 219, 228 }, { 0.62, 176, 182, 194 }, { 1, 240, 243, 249 } }),
		glow = Color3.fromRGB(255, 255, 255),
		text = Color3.fromRGB(16, 18, 24), sub = Color3.fromRGB(44, 48, 58), valHex = "#101218",
		chipText = Color3.fromRGB(240, 244, 252),
	},
	rainbow = {
		bg = seq({ { 0, 255, 128, 128 }, { 0.20, 255, 204, 110 }, { 0.40, 160, 238, 140 }, { 0.60, 116, 208, 255 }, { 0.80, 178, 148, 255 }, { 1, 255, 138, 214 } }),
		rainbow = true,
		text = Color3.fromRGB(12, 12, 16), sub = Color3.fromRGB(34, 34, 44), valHex = "#0C0C10",
		chipText = Color3.new(1, 1, 1),
	},
}
local DARK_TILE = Color3.fromRGB(22, 22, 26)

-- colour of a ColorSequence at position t (0..1)
local function seqAt(cs, t)
	local k = cs.Keypoints
	if t <= k[1].Time then return k[1].Value end
	for i = 2, #k do
		if t <= k[i].Time then
			local p, q = k[i - 1], k[i]
			return p.Value:Lerp(q.Value, (t - p.Time) / math.max(q.Time - p.Time, 1e-6))
		end
	end
	return k[#k].Value
end

-- theme for the two-variety card: the shiny theme when there is one, otherwise one made from the chip colour
local function themeFor(name, style)
	local t = THEMES[tostring(name):lower()]
	if t then return t end
	local b = (style and style.bg) or Color3.fromRGB(90, 90, 100)
	return {
		bg = ColorSequence.new({
			ColorSequenceKeypoint.new(0, b:Lerp(Color3.new(1, 1, 1), 0.55)),
			ColorSequenceKeypoint.new(0.5, b),
			ColorSequenceKeypoint.new(1, b:Lerp(Color3.new(0, 0, 0), 0.15)),
		}),
		glow = b, chipText = b,
	}
end

local function metaText(a)
	local parts = {}
	if a.kg and a.kg ~= "" then parts[#parts + 1] = a.kg end
	if a.players and a.players ~= "" then parts[#parts + 1] = a.players end
	parts[#parts + 1] = timeAgo(a.born)
	if ACC.srvOf(a) ~= "Other" then parts[#parts + 1] = ACC.srvOf(a) end   -- which kind of server
	return table.concat(parts, "  •  ")
end

local CARD_H = 70
local IMG_W   = CONFIG.IMAGES and 60 or 0   -- space kept for the picture on the left

local function makeCard(a, delay)
	-- wrap = layout slot (grows open), card = the visible frame that slides + fades in
	local wrap = mk("Frame", {
		Size = UDim2.new(1, -6, 0, 0), BackgroundTransparency = 1, ClipsDescendants = true, LayoutOrder = -a.seq,
	}, list)
	local c = mk("Frame", {
		Size = UDim2.new(1, 0, 0, CARD_H), Position = UDim2.new(0, 36, 0, 0), BackgroundColor3 = C.card,
	}, wrap)
	corner(c, 8)

	-- one variety = the normal shiny card. TWO varieties = a dark card that the two colours rush into from the
	-- left and the right, clash in the middle and merge (see "clash" below).
	local mutList = a.mutList or {}
	local dual = #mutList >= 2
	local mutName, mut, th, thA, thB
	if dual then
		thA, thB = themeFor(mutList[1].name, mutList[1].style), themeFor(mutList[2].name, mutList[2].style)
	elseif mutList[1] then
		mutName, mut = mutList[1].name, mutList[1].style
		th = THEMES[mutName:lower()]
	end
	local clash
	a._valHex = th and th.valHex or nil
	local txtMain = th and th.text or C.white
	local txtSub  = th and th.sub or C.ash

	-- border takes the colour of the egg variety; themed cards get a thicker glowing one
	local cardStroke = mk("UIStroke", {
		Color = (th and th.glow) or (mut and mut.bg) or C.line,
		Thickness = th and 2.5 or (mut and 2.2 or 1.5),
	}, c)
	if (mut and mut.rainbow) or (th and th.rainbow) then
		mk("UIGradient", { Color = RAINBOW }, cardStroke)
	end
	if dual then   -- border runs from the left variety's colour to the right one's
		cardStroke.Color = Color3.new(1, 1, 1)
		cardStroke.Thickness = 2.5
		mk("UIGradient", {
			Color = ColorSequence.new(thA.glow or Color3.new(1, 1, 1), thB.glow or Color3.new(1, 1, 1)),
		}, cardStroke)
	end

	local bgGrad, sweep, strokeGrad
	if th then
		c.BackgroundColor3 = Color3.new(1, 1, 1)          -- the gradient provides the colour
		c.ClipsDescendants = true
		bgGrad = mk("UIGradient", { Color = th.bg, Rotation = 28 }, c)
		strokeGrad = cardStroke:FindFirstChildOfClass("UIGradient")
		-- glossy top half
		local gloss = mk("Frame", {
			Size = UDim2.new(1, 0, 0.55, 0), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0,
		}, c)
		corner(gloss, 8)
		mk("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) }),
		}, gloss)
		-- light sweep that glides across now and then
		sweep = mk("Frame", {
			Size = UDim2.new(0.22, 0, 2.2, 0), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(-0.3, 0, 0.5, 0),
			Rotation = 18, BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0,
		}, c)
		mk("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.3), NumberSequenceKeypoint.new(1, 1),
			}),
		}, sweep)
	end

	-- picture (egg / pet). Starts empty and fills in once downloaded.
	local img
	if CONFIG.IMAGES then
		local frame = mk("Frame", {
			Size = UDim2.new(0, 52, 0, 52), Position = UDim2.new(0, 8, 0.5, -26), BackgroundColor3 = C.box,
		}, c)
		corner(frame, 8)
		img = mk("ImageLabel", {
			Size = UDim2.new(1, -4, 1, -4), Position = UDim2.new(0, 2, 0, 2), BackgroundTransparency = 1,
			ScaleType = Enum.ScaleType.Fit, Image = "",
		}, frame)
		loadImage(imageUrlsFor(a.egg), function(asset)
			if img and img.Parent then img.Image = asset end
		end)
	end

	local textX = 10 + IMG_W

	-- row 1: pet name (+ variety chip(s) on the right; with two varieties the first one sits on the left)
	local chipSpecs = dual and { mutList[1], mutList[2] } or (mutName and { { name = mutName, style = mut } } or {})
	local chipW = 0   -- total width the chips take (gaps included)
	for i = #chipSpecs, 1, -1 do
		local m = chipSpecs[i]
		local mth = dual and (i == 1 and thA or thB) or th
		local w = TextService:GetTextSize(m.name:upper(), 9, Enum.Font.GothamBlack, Vector2.new(200, 16)).X + (dual and 10 or 14)
		local chip = mk("Frame", {
			Size = UDim2.new(0, w, 0, 16), Position = UDim2.new(1, -(88 + chipW + w), 0, 8),
			BackgroundColor3 = mth and DARK_TILE or m.style.bg,
		}, c)
		corner(chip, 4)
		if not mth and m.style.rainbow then mk("UIGradient", { Color = RAINBOW }, chip) end
		local chipLabel = mk("TextLabel", {
			Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = m.name:upper(),
			TextColor3 = mth and mth.chipText or m.style.fg, Font = Enum.Font.GothamBlack, TextSize = 9,
		}, chip)
		if mth and mth.rainbow then mk("UIGradient", { Color = RAINBOW }, chipLabel) end
		chipW = chipW + w + 4
	end
	local nameLbl = mk("TextLabel", {
		Size = UDim2.new(1, -(textX + 88 + chipW), 0, 20), Position = UDim2.new(0, textX, 0, 6),
		BackgroundTransparency = 1,
		Text = (a.held and "HELD - " or "") .. (a.egg or "Egg"), TextColor3 = txtMain, Font = Enum.Font.GothamBlack, TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	}, c)

	-- row 2: tier badge + value
	local badgeStyle = TIER_BADGE[a.tier]
	local badge = mk("Frame", {
		Size = UDim2.new(0, 68, 0, 16), Position = UDim2.new(0, textX, 0, 29),
		BackgroundColor3 = badgeStyle and badgeStyle.bg or C.track,
	}, c)
	corner(badge, 4)
	if th then mk("UIStroke", { Color = DARK_TILE, Thickness = 1.2 }, badge) end
	mk("TextLabel", {
		Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1,
		Text = (a.tier ~= "" and a.tier or "?"):upper(), TextColor3 = badgeStyle and badgeStyle.fg or C.ashLite,
		Font = Enum.Font.GothamBlack, TextSize = 9,
	}, badge)
	local valLbl = mk("TextLabel", {
		Size = UDim2.new(1, -(textX + 68 + 6 + 84), 0, 16), Position = UDim2.new(0, textX + 74, 0, 29), BackgroundTransparency = 1, RichText = true,
		Text = valueText(a), Font = Enum.Font.GothamBlack, TextSize = 13, TextColor3 = txtMain,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	}, c)

	-- row 3: kg / players / age
	local sub = mk("TextLabel", {
		Size = UDim2.new(1, -(textX + 84), 0, 16), Position = UDim2.new(0, textX, 0, 48), BackgroundTransparency = 1,
		Text = metaText(a), TextColor3 = txtSub, Font = Enum.Font.GothamBold, TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	}, c)

	local join = mk("TextButton", {
		Size = UDim2.new(0, 70, 0, 40), Position = UDim2.new(1, -78, 0.5, -20), BackgroundColor3 = FX.K.join,
		Text = L("join"), TextColor3 = (FX.K.join.R * 0.299 + FX.K.join.G * 0.587 + FX.K.join.B * 0.114) > 0.6 and C.black or C.white, Font = Enum.Font.GothamBlack, TextSize = 16,
	}, c)
	corner(join, 8)
	if th then
		join.BackgroundColor3 = DARK_TILE
		join.TextColor3 = C.white
	end
	join.MouseButton1Click:Connect(function()
		if isExpired(a) or a.robbed then return end
		joinServer(a)
	end)

	-- two varieties: everything normal sits above layer 1, where the colour panes will slide
	if dual then
		c.ClipsDescendants = true
		for _, ch in ipairs(c:GetChildren()) do
			if ch:IsA("GuiObject") then ch.ZIndex = 2 end
		end
	end

	-- keep the shiny layers underneath the text and buttons
	if th then
		for _, ch in ipairs(c:GetChildren()) do
			if ch:IsA("GuiObject") then ch.ZIndex = 2 end
		end
		for _, ch in ipairs(c:GetChildren()) do
			if ch == sweep or (ch:IsA("Frame") and ch.Size.Y.Scale == 0.55) then ch.ZIndex = 1 end
		end
	end

	local items = collect(c)
	setAlpha(items, true)
	local entry = { wrap = wrap, card = c, sub = sub, items = items, join = join, img = img, expired = false }
	cards[a] = entry
	if isExpired(a) then styleExpired(entry) end
	if a.robbed then styleRobbed(entry) end

	-- TWO VARIETIES: the first colour slides in from the left, the second from the right, they hit in the
	-- middle (white flash, border pulse), then the colours merge with a blended glow where they met and the
	-- text turns dark so it stays readable. It plays once and nothing keeps running afterwards.
	if dual then
		local dark, darkSub, darkHex = Color3.fromRGB(16, 16, 22), Color3.fromRGB(44, 48, 58), "#101016"
		local mixCol = seqAt(thA.bg, 0.8):Lerp(seqAt(thB.bg, 0.2), 0.5)

		local function recolor(instant)
			a._valHex = darkHex
			valLbl.Text = valueText(a)
			if instant then
				nameLbl.TextColor3, valLbl.TextColor3, sub.TextColor3 = dark, dark, darkSub
			else
				local ti = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
				TweenService:Create(nameLbl, ti, { TextColor3 = dark }):Play()
				TweenService:Create(valLbl, ti, { TextColor3 = dark }):Play()
				TweenService:Create(sub, ti, { TextColor3 = darkSub }):Play()
			end
		end

		local function pane(thm, pos)
			local p = mk("Frame", {
				Size = UDim2.new(0.52, 0, 1, 0), Position = pos, BackgroundColor3 = Color3.new(1, 1, 1),
				BorderSizePixel = 0, ZIndex = 1,
			}, c)
			corner(p, 8)
			mk("UIGradient", { Color = thm.bg, Rotation = 28 }, p)
			return p
		end

		clash = function(e, instant)
			if not wrap.Parent or stopped then return end
			local left  = pane(thA, instant and UDim2.new(0, 0, 0, 0) or UDim2.new(-0.55, 0, 0, 0))
			local right = pane(thB, instant and UDim2.new(0.48, 0, 0, 0) or UDim2.new(1.03, 0, 0, 0))
			-- soft blended glow over the seam (invisible until the clash)
			local mix = mk("Frame", {
				Size = UDim2.new(0.6, 0, 1, 0), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0),
				BackgroundColor3 = mixCol, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 1,
			}, c)
			corner(mix, 8)
			mk("UIGradient", {
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.12), NumberSequenceKeypoint.new(1, 1),
				}),
			}, mix)
			e.extra = { left, right, mix }

			if instant then   -- already-old alert: just fade in the finished look
				left.BackgroundTransparency, right.BackgroundTransparency = 1, 1
				tween(left, 0.3, { BackgroundTransparency = 0 })
				tween(right, 0.3, { BackgroundTransparency = 0 })
				tween(mix, 0.3, { BackgroundTransparency = 0 })
				recolor(true)
				return
			end

			local slide = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In)   -- speeds up into the hit
			TweenService:Create(left,  slide, { Position = UDim2.new(0, 0, 0, 0) }):Play()
			TweenService:Create(right, slide, { Position = UDim2.new(0.48, 0, 0, 0) }):Play()
			task.delay(0.45, function()
				if not wrap.Parent or stopped then return end
				local flash = mk("Frame", {
					Size = UDim2.new(0.1, 0, 1, 0), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0),
					BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.05, BorderSizePixel = 0, ZIndex = 3,
				}, c)
				mk("UIGradient", {
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1),
					}),
				}, flash)
				tween(flash, 0.35, { Size = UDim2.new(0.9, 0, 1, 0), BackgroundTransparency = 1 })
				tween(mix, 0.45, { BackgroundTransparency = 0 })
				TweenService:Create(cardStroke, TweenInfo.new(0.18, Enum.EasingStyle.Sine, Enum.EasingDirection.Out, 0, true), { Thickness = 4.5 }):Play()
				recolor(false)
				task.delay(0.45, function() flash:Destroy() end)
			end)
		end

		local old = (os.clock() - (a.born or os.clock())) >= 8
		if old and not CONFIG.CLASH_ON_OLD then
			task.delay((delay or 0) + 0.05, function() clash(entry, true) end)
		else
			task.delay((delay or 0) + 0.4, function() clash(entry, false) end)   -- after the card has slid in
		end
	end

	task.delay(delay or 0, function()
		if not wrap.Parent then return end
		tween(wrap, 0.22, { Size = UDim2.new(1, -6, 0, CARD_H) })
		fadeItems(items, 0.28, false)
		tween(c, 0.3, { Position = UDim2.new(0, 0, 0, 0) }, Enum.EasingStyle.Back)
	end)

	-- shine animations (only themed cards): pulsing glow, gliding sweep, flowing rainbow.
	-- These never stop, so they are skipped when CONFIG.LOW_FX is on.
	if th and not CONFIG.LOW_FX then
		task.delay((delay or 0) + 0.7, function()
			if not wrap.Parent then return end
			local pulse = TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
			TweenService:Create(cardStroke, pulse, { Thickness = 3.4, Transparency = 0.35 }):Play()
			if strokeGrad then
				TweenService:Create(strokeGrad, TweenInfo.new(2.6, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1, false), { Rotation = 360 }):Play()
			end
			if th.rainbow and bgGrad then
				bgGrad.Offset = Vector2.new(-0.35, 0)
				TweenService:Create(bgGrad, TweenInfo.new(2.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Offset = Vector2.new(0.35, 0) }):Play()
			end
		end)
		task.spawn(function()
			task.wait((delay or 0) + 0.5 + math.random() * 1.5)
			while wrap.Parent and not stopped do
				sweep.Position = UDim2.new(-0.3, 0, 0.5, 0)
				tween(sweep, 0.9, { Position = UDim2.new(1.3, 0, 0.5, 0) }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
				task.wait(3.3)
			end
		end)
	end
end

local function removeCard(a)
	local e = cards[a]
	if not e then return end
	cards[a] = nil
	-- no per-element fades (that was ~20 tweens per card): the card just slides out and the slot collapses
	tween(e.card, 0.18, { Position = UDim2.new(-1, 0, 0, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	tween(e.wrap, 0.22, { Size = UDim2.new(1, -6, 0, 0) })
	task.delay(0.26, function() e.wrap:Destroy() end)
end

-- staggered removal: expired cards leave one at a time instead of all in the same frame
FX.rmQueue, FX.rmBusy = {}, false
FX.queueRemove = function(a)
	FX.rmQueue[#FX.rmQueue + 1] = a
	if FX.rmBusy then return end
	FX.rmBusy = true
	task.spawn(function()
		while not stopped and #FX.rmQueue > 0 do
			local x = table.remove(FX.rmQueue, 1)
			if cards[x] then
				removeCard(x)
				task.wait(tonumber(CONFIG.REMOVE_DELAY) or 0.04)
			end
		end
		FX.rmBusy = false
	end)
end

-- list order: highest value first (ties: newest first), or newest first
local function sortAlerts(list)
	if (filters.sort or CONFIG.SORT) ~= "newest" then
		table.sort(list, function(x, y)
			local vx, vy = x.valueNum or 0, y.valueNum or 0
			if vx ~= vy then return vx > vy end
			return (x.seq or 0) > (y.seq or 0)
		end)
	else
		table.sort(list, function(x, y) return (x.seq or 0) > (y.seq or 0) end)
	end
end

local function reorderCards()
	local order = {}
	for _, a in ipairs(alerts) do if cards[a] then order[#order + 1] = a end end
	sortAlerts(order)
	for i, a in ipairs(order) do cards[a].wrap.LayoutOrder = i end
end

-- card queue: alerts that still need a card wait here and are built one every CONFIG.CARD_DELAY seconds
local pendingCards, queuedCards, pumping = {}, {}, false
local function pumpCards()
	if pumping then return end
	pumping = true
	task.spawn(function()
		while not stopped and #pendingCards > 0 do
			local a = table.remove(pendingCards, 1)
			queuedCards[a] = nil
			-- skip it if it expired, was filtered out or already has a card in the meantime
			if not cards[a] and passes(a) and table.find(alerts, a) then
				local ok, err = pcall(makeCard, a, 0)
				if not ok then warn("[egg-finder] card error: " .. tostring(err)) end
				reorderCards()
				task.wait(tonumber(CONFIG.CARD_DELAY) or 0.1)
			end
		end
		pumping = false
	end)
end

syncCards = function()
	local shown = 0
	local gap = tonumber(CONFIG.CARD_DELAY) or 0
	for _, a in ipairs(alerts) do
		if passes(a) then
			shown = shown + 1
			if not cards[a] then
				if gap > 0 then
					if not queuedCards[a] then
						queuedCards[a] = true
						pendingCards[#pendingCards + 1] = a
					end
				else
					makeCard(a, 0)
				end
			end
		else
			removeCard(a)
		end
	end
	if #pendingCards > 0 then
		sortAlerts(pendingCards)   -- most valuable first, so the top of the list fills in first
		pumpCards()
	end
	reorderCards()
	emptyLabel.Visible = shown == 0
	emptyLabel.Text = ACC.checking and L("e_checking")
		or ACC.lineText()
		or (not ACC.session) and L("e_offline")
		or (#alerts == 0) and L("e_waiting") or L("e_nomatch")
end
env.EGG_HUB_SYNC = syncCards

-- v14: waiting in line for a free seat -> what the empty list says (nil = not waiting)
ACC.lineText = function()
	local S = ACC.session
	local fs = S and S.free and S.fs
	if not (fs and not fs.seat and tonumber(fs.pos)) then return nil end
	local w = (tonumber(fs.waitMs) or 0) / 1000 - (os.clock() - (S.fsAt or os.clock()))
	if w <= 0 then return L("e_lineO") end
	return string.format(L("e_line"), fs.pos, w < 60 and "1 min" or (math.ceil(w / 60) .. " min"))
end
task.spawn(function()   -- the turn / line countdowns
	while not stopped do
		task.wait(1)
		local S = ACC.session
		if S and S.free and S.fs then
			pcall(ACC.refreshStatus)
			local tx = ACC.lineText()
			if tx and emptyLabel.Visible then emptyLabel.Text = tx end
		end
	end
end)
local function addAlert(a, skipSync)
	if type(a) ~= "table" or not a.jobId then return end
	if a.id and a.id > lastId then lastId = a.id end
	for _, e in ipairs(alerts) do
		if a.id and e.id == a.id then return end
	end
	-- REPEAT FILTER: an egg that is the same as one from the PREVIOUS cycle (same server +
	-- same pet + same kg) is a leftover that got reported late, so it is never listed or joined.
	-- Every egg is remembered here first (even expired history ones), so the next cycle can compare.
	if CONFIG.HIDE_REPEATS and CONFIG.CYCLE_SYNC then
		local cyc = auto.cycleOf(a)
		local pet = tostring(a.egg or ""):lower():gsub("%s+egg$", ""):gsub("%s+", " ")
		local kgN = tonumber(tostring(a.kg or ""):match("[%d%.]+"))
		local kg  = kgN and ("%.2f"):format(kgN) or tostring(a.kg or ""):lower()
		local key = tostring(a.jobId) .. "|" .. pet .. "|" .. kg
		local seen = auto.seenCycles
		if not seen then seen = {} auto.seenCycles = seen end
		local prev = seen[cyc - 1]
		if prev and prev[key] then return nil end      -- same egg as last cycle: hide it
		local cur = seen[cyc]
		if not cur then cur = {} seen[cyc] = cur end
		cur[key] = true
		for c in pairs(seen) do                        -- keep only the last few cycles
			if c < cyc - 2 then seen[c] = nil end
		end
	end
	-- latency probe: only for brand-new alerts (not history) that carry the hopper's send time
	if CONFIG.DEBUG_LATENCY and tonumber(a.sent) and a.sent > 0 and (tonumber(a.age) or 0) < 10000 then
		local now = DateTime.now().UnixTimestampMillis
		local ts  = tonumber(a.ts) or now
		-- the card shows hopper->relay: that one compares the hopper's clock with the relay's, and both
		-- are accurate. (now - sent would use THIS device's clock, which can be seconds off and
		-- showed up as a negative delay.) The last number printed is relay->you PLUS this device's clock error.
		a.lat = math.max(0, ts - a.sent)
		print(("[latency] %s | hopper->relay %dms | relay->you+clock error %dms | via %s")
			:format(tostring(a.egg), ts - a.sent, now - ts, wsLive and "WebSocket" or "HTTP"))
	end
	seqCount = seqCount + 1
	a.seq = seqCount
	a.valueNum = tonumber(a.value) or 0
	local maxValue = tonumber(CONFIG.MAX_VALUE) or 0
	if maxValue > 0 and a.valueNum > maxValue then return nil end   -- over the value cap: never listed
	a.born = os.clock() - ((tonumber(a.age) or 0) / 1000)

	-- all eggs of a wave disappear together: one deadline per session, counted from
	-- the first egg reported in it. An egg born after that deadline starts a new session.
	if CONFIG.CYCLE_SYNC then
		-- The egg dies at the next 5-minute boundary after it was reported. This is worked out
		-- on the RELAY's clock (alert time `ts`, plus `age` = how old it was when the relay sent
		-- it to us) and turned into a countdown on this device, so it does not matter if this
		-- device's own clock is seconds off. History alerts from an earlier cycle arrive expired.
		local period = tonumber(CONFIG.CYCLE_SECS) or 300
		local tsMs   = tonumber(a.ts)
		if tonumber(a.left) then
			a.expireAt = os.clock() + a.left / 1000
			a.cyc = math.floor((os.time() + a.left / 1000 - 1) / period)
		elseif tsMs then
			local foundMs  = tonumber(a.found) or tsMs   -- when the egg was SEEN (a slow hopper post must not make an old egg look new)
			local expiry   = (math.floor(foundMs / 1000 / period) + 1) * period
			local relayNow = (tsMs + (tonumber(a.age) or 0)) / 1000
			a.expireAt = os.clock() + (expiry - relayNow)
		else
			-- no relay timestamp on this alert: fall back to this device's clock
			local reported = os.time() - math.floor((tonumber(a.age) or 0) / 1000)
			a.expireUnix = (math.floor(reported / period) + 1) * period
		end
	else
		if not sessionEnd or a.born >= sessionEnd then
			sessionEnd = a.born + CONFIG.EXPIRE_SECS
		end
		a.expireAt = sessionEnd
	end

	-- an egg from an earlier cycle (already over) is never listed at all
	if CONFIG.REMOVE_ON_EXPIRE and isExpired(a) then return nil end

	-- clean the name and pin the tier from the table so it can never be mislabelled
	a.egg = tostring(a.egg or "Egg"):gsub("%s+[Ee]gg$", "")
	local mutRaw = a.mutation or a.mutations or a.variety or a.variant or a.mut
	local prefix, rest = splitMutationPrefix(a.egg)
	local mlist = readMutations(mutRaw)
	if prefix then
		a.egg = rest
		if #mlist == 0 then mlist = readMutations(prefix) end
	end
	a.mutList = mlist   -- every variety, in order (two = the clash card)
	do
		local names = {}
		for _, m in ipairs(mlist) do names[#names + 1] = m.name end
		a.mutation = #names > 0 and table.concat(names, ", ") or nil   -- nil when none
	end
	a.tier = PET_TIER[norm(a.egg)] or tostring(a.tier or "")
	auto.observe(a)

	table.insert(alerts, 1, a)
	if FX.min and FX.bump and passes(a) and (tonumber(a.age) or 0) < 8000 then FX.bump() end
	do
		local cap = tonumber(CONFIG.MAX_CARDS) or 0
		if cap > 0 then
			local lowCount = 0
			for _, x in ipairs(alerts) do if LOW_TIER[x.tier] then lowCount = lowCount + 1 end end
			for i = #alerts, 1, -1 do   -- oldest first; top tiers are skipped
				if lowCount <= cap then break end
				if LOW_TIER[alerts[i].tier] then
					removeCard(table.remove(alerts, i))
					lowCount = lowCount - 1
				end
			end
		end
	end
	if not skipSync then syncCards() end
	return a
end

-- minimise: the window shrinks into the icon box above the Shop button; tap the box to bring it back
FX.bump = function()
	FX.unread = FX.unread + 1
	FX.badge.Text = FX.unread > 99 and "99+" or tostring(FX.unread)
	FX.badge.Visible = true
	if FX.miniScale then
		FX.miniScale.Scale = 1.18
		tween(FX.miniScale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
	end
end
FX.minimize = function()
	if FX.min then return end
	FX.min = true
	FX.unread = 0
	FX.badge.Visible = false
	hidePopup(openPopup)
	tween(mainScale, 0.18, { Scale = 0.6 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	task.delay(0.19, function()
		if not FX.min or stopped then return end
		main.Visible = false
		FX.mini.Visible = true
		FX.miniScale.Scale = 0.5
		tween(FX.miniScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	end)
end
FX.restore = function()
	if not FX.min then return end
	FX.min = false
	FX.unread = 0
	FX.badge.Visible = false
	FX.mini.Visible = false
	main.Visible = true
	mainScale.Scale = 0.6
	tween(mainScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
end
-- RESIZE: drag the grip (dots) in the bottom-right corner of the window. The size is remembered.
do
	local SIZE_FILE = "PVFinder_size.json"
	local MIN_W, MIN_H, MAX_W, MAX_H = 300, 340, 640, 900
	local function setSize(w, h)
		local cam = workspace.CurrentCamera
		local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
		local maxW = math.max(MIN_W, math.min(MAX_W, vp.X - 10))
		local maxH = math.max(MIN_H, math.min(MAX_H, vp.Y - 10))
		main.Size = UDim2.new(0, math.clamp(w, MIN_W, maxW), 0, math.clamp(h, MIN_H, maxH))
	end
	local function saveSize()
		if type(writefile) ~= "function" then return end
		pcall(writefile, SIZE_FILE, HttpService:JSONEncode({ main.Size.X.Offset, main.Size.Y.Offset }))
	end
	pcall(function()   -- restore the last size
		if type(isfile) == "function" and type(readfile) == "function" and isfile(SIZE_FILE) then
			local d = HttpService:JSONDecode(readfile(SIZE_FILE))
			if type(d) == "table" and tonumber(d[1]) and tonumber(d[2]) then setSize(tonumber(d[1]), tonumber(d[2])) end
		end
	end)

	local grip = mk("TextButton", {
		Name = "ResizeGrip", Size = UDim2.new(0, 36, 0, 36), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 60,
	}, main)
	for r = 0, 2 do
		for c = 0, 2 do
			if c + r >= 2 then   -- 6 dots in a triangle
				local dot = mk("Frame", {
					Size = UDim2.new(0, 3, 0, 3), AnchorPoint = Vector2.new(1, 1), BackgroundColor3 = C.ashLite, BorderSizePixel = 0,
					Position = UDim2.new(1, -(8 + (2 - c) * 5), 1, -(8 + (2 - r) * 5)), ZIndex = 61,
				}, grip)
				corner(dot, 2)
			end
		end
	end

	local sizing, startIn, startW, startH
	grip.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			sizing, startIn = true, i.Position
			startW, startH = main.Size.X.Offset, main.Size.Y.Offset
			hidePopup(openPopup)
			i.Changed:Connect(function()
				if i.UserInputState == Enum.UserInputState.End then sizing = false saveSize() end
			end)
		end
	end)
	UIS.InputChanged:Connect(function(i)
		if sizing and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = (i.Position - startIn) / math.max(mainScale.Scale, 0.1)
			setSize(startW + d.X, startH + d.Y)
		end
	end)
end

I18N.hooks[#I18N.hooks + 1] = function()
	ACC.refreshStatus()
	refreshAutoUI(false)
	refreshSortUI()
	if auto.ui then auto.ui.off.Text = L("a_offbtn") end
	if auto.ui and auto.ui.frame then
		for _, ch in ipairs(auto.ui.frame:GetChildren()) do
			if ch:IsA("TextLabel") and ch.Font == Enum.Font.GothamBold and ch.TextSize == 13 then ch.Text = L("a_title") end
		end
	end
	for _, o in ipairs(RARITY.options) do
		if optButtons[o.id] then optButtons[o.id].Text = RARITY.lab(o) end
		if o.id == filters.rarity then rarityVal.Text = RARITY.short(o) end
	end
	for a, e in pairs(cards) do
		if e.join then e.join.Text = (e.robbed or a.robbed) and L("robbed") or L("join") end
		if e.sub and e.sub.Parent then e.sub.Text = metaText(a) end
	end
	syncCards()
	local b = ACC.ban
	if b and b.frame.Visible and b.kind then ACC.banner(b.kind, b.opts) end
end

btnMin.MouseButton1Click:Connect(FX.minimize)
btnClose.MouseButton1Click:Connect(function()
	if ACC.ban and ACC.ban.kind == "expired" then   -- closing the joiner ends the "expired" message
		local last = ACC.readLastKey()
		last.expired = false
		ACC.writeLastKey(last)
	end
	stopped = true
	env.EGG_HUB_RUNNING = nil
	env.EGG_HUB_SYNC = nil
	fadeItems(collect(main), 0.2, true, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	tween(mainScale, 0.2, { Scale = 0.9 })
	task.delay(0.25, function() gui:Destroy() end)
end)

-- live "x ago" refresh
task.spawn(function()
	while not stopped do
		if CONFIG.REMOVE_ON_EXPIRE then
			for i = #alerts, 1, -1 do   -- cycle over: the card slides out (one at a time) and the egg is forgotten
				local a = alerts[i]
				if isExpired(a) then
					FX.queueRemove(a)
					table.remove(alerts, i)
				end
			end
		end
		for a, e in pairs(cards) do
			if e.sub and e.sub.Parent then e.sub.Text = metaText(a) end
			if not e.expired and isExpired(a) then styleExpired(e) end
		end
		ACC.refreshStatus()
		if FX.dot then FX.dot.BackgroundColor3 = (ACC.session and not ACC.connBad) and Color3.fromRGB(90, 255, 150) or C.ash end
		local S = ACC.session
		if S and not S.free and not S.unlimited and os.clock() >= S.expireClock and not ACC.rechecking then
			ACC.rechecking = true
			task.delay(3, function() ACC.rechecking = false end)
			ACC.token = nil
			ACC.logout("Your key time has run out.")
		end
		task.wait(1)
	end
end)

-- --------------------------------------------------------------- data sources
ACC.q = function(v) return HttpService:UrlEncode(tostring(v)) end
-- a feed lives only while a login is active and nothing newer (another login / a logout) has started since
ACC.live = function(g) return not stopped and ACC.session ~= nil and g == ACC.gen end
ACC.setLeft = function(sec, bots, name)
	local S = ACC.session
	if not S then return end
	if tonumber(sec) then S.unlimited = false; S.expireClock = os.clock() + tonumber(sec) end
	if type(bots) == "table" then S.bots = bots end
	if type(name) == "string" then S.name = name end
	ACC.refreshStatus()
end

ACC.nowMs = function() return DateTime.now().UnixTimestampMillis + (ACC.skew or 0) end
-- egg weight short, like the website: 67304.42 -> 67.3K, 1787100 -> 1.79M
ACC.short = function(v)
	for _, u in ipairs({ { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } }) do
		if v >= u[1] then
			local n = v / u[1]
			local t = n >= 100 and ("%d"):format(math.floor(n + 0.5)) or n >= 10 and ("%.1f"):format(n) or ("%.2f"):format(n)
			if t:find("%.") then t = t:gsub("0+$", ""):gsub("%.$", "") end
			return t .. u[2]
		end
	end
	return ("%g"):format(math.floor(v * 10 + 0.5) / 10)
end
-- an egg the relay already knows was robbed: its card says so straight away
ACC.markRobbed = function(a)
	if not a or a.robbed then return end
	a.robbed = true
	local e = cards[a]
	if e and e.join then styleRobbed(e) end
end
-- the relay's egg -> the card format this window always used
ACC.conv = function(e)
	if type(e) ~= "table" then return nil end
	return {
		id = tonumber(e.id), placeId = tostring(e.placeId or ""), jobId = e.jobId, egg = e.name, tier = e.tier,
		value = tonumber(e.value) or 0, mutation = e.mutation, kg = tonumber(e.kg) and (ACC.short(tonumber(e.kg)) .. " kg") or "", players = "",
		left = tonumber(e.ends) and math.max(0, e.ends - ACC.nowMs()) or nil,
		age = tonumber(e.found) and math.max(0, ACC.nowMs() - e.found) or 0,   -- how long ago the radar found it (survives re-running the script)
	 wasRobbed = (tonumber(e.robbed) or 0) > 0,
	}
end
-- who you are to the relay (free / key / owner), your time left and your limit
ACC.applyStatus = function(st)
	if type(st) ~= "table" or not st.access then return end
	local S = ACC.session
	if not S then return end
	if tonumber(st.now) then ACC.skew = st.now - DateTime.now().UnixTimestampMillis end
	if (st.why == "moved" or st.why == "expired" or st.why == "revoked") and ACC.token then
		ACC.token = nil
		if st.why ~= "moved" then ACC.saveAcc(nil) end
		ACC.notifyLogin(st.why == "moved" and "Your key is now used on another Roblox account." or st.why == "expired" and "Your key has ended." or "Your key was turned off.")
	end
	local wasFree = S.free
	S.free = st.access == "free"
	S.staff = st.access == "staff"
	S.unlimited = st.access == "staff" or (not S.free and not tonumber(st.expiresAt))
	if tonumber(st.expiresAt) then S.expireClock = os.clock() + math.max(0, (st.expiresAt - ACC.nowMs()) / 1000) end
	if type(st.name) == "string" and st.name ~= "" then S.name = st.name end
	S.freeMax, S.delayMs, S.limit = tonumber(st.freeMax), tonumber(st.delayMs), tonumber(st.limit)
	S.fs = (S.free and type(st.free) == "table" and st.free.on) and st.free or nil   -- v14: free seats (nil = system off)
	S.fsAt = os.clock()
	ACC.refreshStatus()
	if wasFree ~= S.free then
		if S.free and auto.pop then hidePopup(auto.pop) end   -- lost the key: close the auto join menu
		refreshAutoUI(true)
	end
	if wasFree ~= nil and wasFree ~= S.free then   -- key added / ran out while the window is open
		if S.free then
			ACC.writeLastKey({ label = S.name or LocalPlayer.Name, expired = true })
			ACC.bannerForFree(false)
		else
			ACC.writeLastKey({ label = S.name or LocalPlayer.Name, expired = false })
			ACC.banner("verified", { name = S.name or LocalPlayer.Name, hideAfter = 3 })
		end
	end
	FX.sync()
end

-- an egg the relay no longer has: still inside its cycle (and within your limit) = it was robbed, so the
-- card stays and says "Robbed"; otherwise it is removed. Returns true when the card was removed.
ACC.gone = function(a, i)
	local S = ACC.session
	local max = S and (S.free and (S.freeMax or 20e9) or S.limit) or nil
	local fits = (not max) or (a.valueNum or 0) <= max
	if fits and not isExpired(a) and auto.secsLeft(a) > 3 then
		if not a.robbed then
			a.robbed = true
			local e = cards[a]
			if e and e.join then styleRobbed(e) end
		end
		return false
	end
	table.remove(alerts, i)
	removeCard(a)
	return true
end
-- the same egg came back (dropped on the floor again and re-reported): the old "Robbed" card goes
ACC.unrob = function(fresh)
	if type(fresh) ~= "table" then return end
	local name = (tostring(fresh.name or "Egg"):gsub("%s+[Ee]gg$", ""))
	for i = #alerts, 1, -1 do
		local a = alerts[i]
		if a.robbed and a.jobId == fresh.jobId and a.egg == name and a.valueNum == (tonumber(fresh.value) or 0) then
			table.remove(alerts, i)
			removeCard(a)
		end
	end
end

-- the relay's full list: replaces everything shown
ACC.syncList = function(list, autoJoin)
	local keep = {}
	for _, e in ipairs(list or {}) do if e.id then keep[tonumber(e.id)] = true end end
	for i = #alerts, 1, -1 do
		local a = alerts[i]
		if not keep[a.id] then ACC.gone(a, i) end
	end
	for _, e in ipairs(list or {}) do ACC.unrob(e) end
	local fresh = {}
	for i = #(list or {}), 1, -1 do
		local c = ACC.conv(list[i])
		local a = addAlert(c, true)
		if a then fresh[#fresh + 1] = a end
		if c and c.wasRobbed then for _, x in ipairs(alerts) do if x.id == c.id then ACC.markRobbed(x) end end end
	end
	syncCards()
	if autoJoin then for _, a in ipairs(fresh) do tryAutoJoin(a) end end
end

ACC.go = function(e)
	if type(e) ~= "table" or not e.jobId then return end
	local id, a = tonumber(e.id), nil
	for _, x in ipairs(alerts) do if x.id == id then a = x end end
	if not a then a = addAlert(ACC.conv(e)) end
	if not a then a = ACC.conv(e); a.valueNum = a.value end
	autoDone[a.jobId] = true
	ACC.via = "auto"
	ACC.banner("verified", { name = "Window: " .. tostring(a.egg or "egg"), hideAfter = 3 })
	joinServer(a)
end
local function handleMessage(raw)
	local ok, d = pcall(function() return HttpService:JSONDecode(raw) end)
	if not ok or type(d) ~= "table" then return end
	if d.type == "kicked" then
		warn("[PV Finder] " .. tostring(d.reason or "disconnected"))
	elseif not ACC.session then
		return
	elseif d.type == "access" then
		ACC.applyStatus(d)
	elseif d.type == "go" then
		ACC.go(d.egg)
	elseif d.type == "robbed" and type(d.ids) == "table" then
		local gone = {}
		for _, id in ipairs(d.ids) do gone[tonumber(id)] = true end
		for _, a in ipairs(alerts) do if a.id and gone[a.id] then ACC.markRobbed(a) end end
	elseif d.type == "sync" and type(d.eggs) == "table" then
		if tonumber(d.now) then ACC.skew = d.now - DateTime.now().UnixTimestampMillis end
		ACC.syncList(d.eggs, false)
	elseif d.type == "egg" then
		ACC.unrob(d.egg)
		local c = ACC.conv(d.egg)
		local a = addAlert(c)
		if a and c.wasRobbed then ACC.markRobbed(a) end
		if a then tryAutoJoin(a) end
	elseif d.type == "drop" and type(d.ids) == "table" then
		local gone = {}
		for _, id in ipairs(d.ids) do gone[id] = true end
		for i = #alerts, 1, -1 do
			local a = alerts[i]
			if a.id and gone[a.id] then ACC.gone(a, i) end
		end
		syncCards()
	end
end

ACC.who = function() return ("g=1&uid=%s&name=%s&job=%s"):format(ACC.q(LocalPlayer.UserId), ACC.q(LocalPlayer.Name), ACC.q(game.JobId)) end
ACC.path = function() return FX.RADARS[FX.radar] or "/kinzaro" end
-- one request to the radar (relay): returns status code, decoded body
ACC.call = function(method, p, body, token)
	if not reqFn then return nil, nil end
	local opt = { Url = CONFIG.HUB_HTTP .. ACC.path() .. p, Method = method, Timeout = 15, Headers = {} }
	if token then opt.Headers["Authorization"] = "Bearer " .. token end
	if body then opt.Headers["Content-Type"] = "application/json"; opt.Body = HttpService:JSONEncode(body) end
	local ok, res = pcall(reqFn, opt)
	if not (ok and type(res) == "table") then return nil, nil end
	local okj, d = pcall(function() return HttpService:JSONDecode(res.Body or res.body or "") end)
	return tonumber(res.StatusCode or res.status), okj and type(d) == "table" and d or nil
end

local function runWebSocket(gen)
	local S = ACC.session
	if not (S and WebSocket and WebSocket.connect) then return false end
	local ok, ws = pcall(WebSocket.connect, CONFIG.HUB_WS .. ACC.path() .. "/pv/ws?t=" .. ACC.q(ACC.token or "") .. "&" .. ACC.who())
	if not ok or not ws then return false end
	setHub("LIVE", true)
	wsLive = true
	local closed = false
	ws.OnMessage:Connect(function(raw) if gen == ACC.gen then handleMessage(raw) end end)
	ws.OnClose:Connect(function() closed = true end)
	while not closed and ACC.live(gen) do task.wait(0.5) end
	if not closed then pcall(function() ws:Close() end) end
	wsLive = false
	if ACC.live(gen) then setHub("RECONNECT", false) end
	return true
end

-- one HTTP read of the whole list (startup, executors without WebSocket, and while the WebSocket reconnects)
ACC.fetch = function()
	local code, d = ACC.call("GET", "/pv/site/list?" .. ACC.who(), nil, ACC.token)
	if code ~= 200 or not (d and d.ok) then return nil end
	if tonumber(d.now) then ACC.skew = d.now - DateTime.now().UnixTimestampMillis end
	if type(d.go) == "table" then local g = d.go; task.defer(function() ACC.go(g) end) end   -- the owner's Window picked an egg for us
	return d
end

local pollPrimed = false
local function runPolling(seconds, gen)
	if not reqFn then return end
	local t0 = os.clock()
	setHub("POLL", true)
	while ACC.live(gen) and os.clock() - t0 < seconds do
		local d = ACC.fetch()
		if d and ACC.live(gen) then
			ACC.applyStatus(d)
			ACC.syncList(d.eggs, pollPrimed)
			pollPrimed = true
			setHub("POLL", true)
		elseif ACC.live(gen) then
			setHub("OFFLINE", false)
		end
		task.wait(2)
	end
end

-- one quick pull of the whole list (startup, and a bridge while the WebSocket is connecting)
local function pull(autoJoin, gen)
	if not ACC.live(gen) then return end
	local d = ACC.fetch()
	if not (d and ACC.live(gen)) then return end
	ACC.applyStatus(d)
	ACC.syncList(d.eggs, autoJoin)
end

-- demo mode: fake alerts built from the real pet lists, so tiers are always right
local function runDemo()
	setHub("DEMO", true)
	local pool = {}
	for tier, names in pairs(PET_LISTS) do
		for _, n in ipairs(names) do pool[#pool + 1] = { n, tier } end
	end
	local muts = { "Golden", "Silver", "Rainbow", "Diamond", "Rainbow, Golden", "Silver, Diamond", "None", "None" }
	local id = 0
	while not stopped do
		id = id + 1
		local e = pool[math.random(#pool)]
		addAlert({
			id = 1000 + id, placeId = tostring(game.PlaceId), jobId = "demo-" .. id,
			egg = e[1], tier = e[2],
			-- spread values from millions up to quadrillions so the slider has something to filter
			value = 10 ^ (6 + math.random() * 9),
			kg = ("%.2f Kg"):format(math.random(200, 1500) / 10),
			mutation = muts[math.random(#muts)], players = math.random(1, 4) .. "/7", age = 0,
		})
		task.wait(5)
	end
end

-- if we just arrived in the server we joined for, show the egg box
do
	local t = readTarget()
	if t and t.egg and t.jobId and t.jobId == game.JobId then
		target = t
		-- arrived in the egg's server: Auto Join switches off (re-enable it when you are done)
		if auto.on then
			auto.on = false
			if auto.mode == "once" then auto.mode = nil end
			saveSettings()
			refreshAutoUI(false)
		end
		startMonitor()
	elseif type(writefile) == "function" then
		pcall(writefile, TARGET_FILE, "{}")
	end
end

-- open animation: collect the (still empty) window first, hide it, fade it in...
syncCards()
do
	local mainItems = collect(main)
	setAlpha(mainItems, true)
	fadeItems(mainItems, 0.3, false)
	tween(mainScale, 0.38, { Scale = 1 }, Enum.EasingStyle.Back)
end

-- looping animations (started once the window has faded in): travelling border shine, pulsing live dot,
-- sliding shimmer under the title, breathing "waiting" text, glowing minimised box
task.delay(0.7, function()
	if stopped or CONFIG.LOW_FX then return end
	pcall(function()
		local spin  = TweenInfo.new(4, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1, false)
		local pulse = TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
		TweenService:Create(FX.grad, spin, { Rotation = 360 }):Play()
		TweenService:Create(FX.miniGrad, spin, { Rotation = 360 }):Play()
		TweenService:Create(FX.dot, pulse, { BackgroundTransparency = 0.7 }):Play()
		TweenService:Create(FX.miniStroke, pulse, { Thickness = 4.5 }):Play()
		TweenService:Create(emptyLabel, TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { TextTransparency = 0.65 }):Play()
		FX.shimmer.Offset = Vector2.new(-1, 0)
		TweenService:Create(FX.shimmer, TweenInfo.new(2.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, false), { Offset = Vector2.new(1, 0) }):Play()
	end)
end)

-- ------------------------------------------------------------- status banner (top middle)
-- Every start (so also after every hop): "Verifying...", then ONE of:
--   key accepted         -> "Verified! Hello [key name]"                 (3 seconds)
--   key expired          -> "[key name] your key has expired..."        (stays until a new key or the joiner is closed)
--   no key, first run    -> welcome + what Free mode shows              (5 minutes, or until the next server)
--   no key               -> "You are on Free mode, visit ..."           (stays)
-- Roblox can't open a browser, so tapping the link copies it.
-- Everything lives in ACC so this script stays under Lua's 200-locals limit.
ACC.SHOP_URL    = ""   -- no shop link: access is given on Discord
ACC.welcomeFile = "PVFinder_welcomed_" .. tostring(LocalPlayer.UserId) .. ".txt"
ACC.lastKeyFile = "PVFinder_lastkey.json"
ACC.readLastKey = function()
	local ok, d = pcall(function()
		if isfile and readfile and isfile(ACC.lastKeyFile) then return HttpService:JSONDecode(readfile(ACC.lastKeyFile)) end
	end)
	return (ok and type(d) == "table") and d or {}
end
ACC.writeLastKey = function(t) pcall(function() if writefile then writefile(ACC.lastKeyFile, HttpService:JSONEncode(t)) end end) end
-- true only the very first time this Roblox account runs the joiner on this device (with or without a key)
ACC.firstRun = function()
	if not (isfile and writefile) then return false end
	local ok, seen = pcall(isfile, ACC.welcomeFile)
	if not ok or seen then return false end
	pcall(writefile, ACC.welcomeFile, tostring(os.time()))
	return true
end
ACC.rt = function(s) return (tostring(s or ""):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"):gsub('"', "&quot;")) end

ACC.banBuild = function()
	if ACC.ban then return ACC.ban end
	local b = {}
	b.frame = mk("Frame", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -160), Size = UDim2.new(0, 460, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Color3.new(1, 1, 1), Visible = false, ZIndex = 50,
	}, gui)
	corner(b.frame, 12)
	mk("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(30, 30, 34), Color3.fromRGB(11, 11, 13)) }, b.frame)
	local st = mk("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 2 }, b.frame)
	mk("UIGradient", { Color = FX.shine }, st)
	mk("UIPadding", { PaddingTop = UDim.new(0, 14), PaddingBottom = UDim.new(0, 14), PaddingLeft = UDim.new(0, 20), PaddingRight = UDim.new(0, 20) }, b.frame)
	mk("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, b.frame)
	b.scale = mk("UIScale", { Scale = 1 }, b.frame)   -- grows on big (PC) screens, see ACC.banner
	local function line(order, font, size, color, class)
		return mk(class or "TextLabel", {
			LayoutOrder = order, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
			Text = "", RichText = true, TextWrapped = true, Font = font, TextSize = size, TextColor3 = color, ZIndex = 51,
		}, b.frame)
	end
	b.title = line(1, Enum.Font.GothamBlack, 19, C.white)
	b.body  = line(2, Enum.Font.GothamMedium, 15, C.light)
	b.link  = line(3, Enum.Font.GothamBold, 15, C.white, "TextButton")
	b.link.AutoButtonColor = false
	b.note  = line(4, Enum.Font.GothamMedium, 12, C.ashLite)
	b.link.MouseButton1Click:Connect(function()
		local ok = pcall(function() (setclipboard or toclipboard or set_clipboard)(ACC.SHOP_URL) end)
		b.note.Text = ok and "Link copied! Paste it in your browser." or ("Type " .. ACC.SHOP_URL .. " in your browser.")
		b.note.TextColor3 = C.white
		b.note.Visible = true
		b.copyGen = (b.copyGen or 0) + 1
		local g = b.copyGen
		task.delay(3, function()
			if b.copyGen ~= g or not b.frame.Parent then return end
			b.note.Text, b.note.TextColor3 = b.noteText or "", C.ashLite
			b.note.Visible = b.note.Text ~= ""
		end)
	end)
	ACC.ban = b
	return b
end

-- moves the joiner window down while the banner would cover it, and back up afterwards
ACC.banShift = function(want)
	local b = ACC.ban
	if not b then return end
	local cur = b.shift or 0
	local need = 0
	if want and main.Visible and b.frame.Visible then
		local cam = workspace.CurrentCamera
		local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
		local bw, bh = b.frame.AbsoluteSize.X, b.frame.AbsoluteSize.Y
		local bLeft, bBottom = vp.X / 2 - bw / 2, 10 + bh + 8
		local mPos, mSize = main.AbsolutePosition, main.AbsoluteSize
		local top = mPos.Y - cur
		if mPos.X < bLeft + bw and mPos.X + mSize.X > bLeft and top < bBottom then need = math.ceil(bBottom - top) end
	end
	if need == cur then return end
	b.shift = need
	tween(main, 0.25, { Position = main.Position + UDim2.new(0, 0, 0, need - cur) })
end

ACC.banner = function(kind, opts)
	if stopped or CONFIG.DEMO then return end
	opts = opts or {}
	local b = ACC.banBuild()
	b.gen = (b.gen or 0) + 1
	local gen = b.gen
	b.kind = kind
	b.opts = opts   -- kept so a language switch can show the same banner again
	local link, body, note = nil, "", ""
	if kind == "verifying" then
		b.title.Text = L("b_verifying") .. "..."
	elseif kind == "verified" then
		b.title.Text = L("b_verified")
		body = (opts.name and opts.name ~= "") and L("b_hello", ACC.rt(opts.name)) or L("b_welcomeback")
	elseif kind == "expired" then
		b.title.Text = L("b_ended")
		body = L("b_ended_body")
	elseif kind == "welcome" then
		local S = ACC.session or {}
		local max = tonumber(S.freeMax) or 0
		local cap = tonumber(CONFIG.MAX_VALUE) or 0
		if cap > 0 and max > cap then max = cap end   -- the value cap also limits Free Mode
		local delay = (tonumber(S.delayMs) or 0) / 1000
		local delayText = delay > 0 and (("%g"):format(math.floor(delay * 10 + 0.5) / 10) .. "s") or L("b_nodelay")
		b.title.Text = L("b_welcome", ACC.rt(LocalPlayer.Name), ACC.rt(CONFIG.TITLE))
		body = (max >= 1e18) and L("b_free_all", delayText) or L("b_free_cap", fmt(max), delayText)
		note = L("b_note")
	elseif kind == "blocked" then
		b.title.Text = L("b_blocked")
		body = L("b_blocked_body")
	else -- "free"
		b.title.Text = L("b_freemode")
		local S = ACC.session or {}
		local d = math.floor((tonumber(S.delayMs) or 0) / 100) / 10
		body = L("b_free_body", fmt(tonumber(S.freeMax) or 20e9), d > 0 and (("%g"):format(d) .. "s") or L("b_nodelay"))
		note = L("b_note")
		opts.hideAfter = opts.hideAfter or 8
	end
	b.body.Text, b.body.Visible = body, body ~= ""
	b.link.Text, b.link.Visible = link or "", link ~= nil
	b.noteText = note
	b.note.Text, b.note.TextColor3, b.note.Visible = note, C.ashLite, note ~= ""

	-- size: phones keep the normal size, bigger screens (PC) scale it up so it is easy to read
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	local sc = math.clamp(vp.Y / 720, 1, 1.45)
	b.scale.Scale = sc
	b.frame.Size = UDim2.new(0, math.min(520, (vp.X - 24) / sc), 0, 0)
	if not b.frame.Visible then
		b.frame.Position = UDim2.new(0.5, 0, 0, -160)
		b.frame.Visible = true
		tween(b.frame, 0.35, { Position = UDim2.new(0.5, 0, 0, 10) }, Enum.EasingStyle.Back)
	end
	task.delay(0.05, function() if b.gen == gen then ACC.banShift(true) end end)

	if kind == "verifying" then   -- animated dots while the relay answers
		task.spawn(function()
			local n = 0
			while b.gen == gen and not stopped do
				n = n % 3 + 1
				b.title.Text = L("b_verifying") .. string.rep(".", n)
				task.wait(0.35)
			end
		end)
	end
	if opts.hideAfter then
		task.delay(opts.hideAfter, function()
			if b.gen ~= gen then return end
			if opts.back then ACC.bannerBack() else ACC.bannerHide() end
		end)
	end
end

ACC.bannerHide = function()
	local b = ACC.ban
	if not b or not b.frame.Visible then return end
	b.gen = (b.gen or 0) + 1
	b.kind = nil
	local gen = b.gen
	ACC.banShift(false)
	tween(b.frame, 0.25, { Position = UDim2.new(0.5, 0, 0, -(b.frame.AbsoluteSize.Y + 30)) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.delay(0.27, function() if b.gen == gen then b.frame.Visible = false end end)
end

-- after a short message: show whatever belongs on screen again (free / expired reminder), or nothing
ACC.bannerBack = function()
	local S = ACC.session
	if S and not S.free then return ACC.bannerHide() end
	ACC.bannerForFree(false)
end

-- a key was accepted: remember its name (for the "expired" message later) and say hello for 3 seconds
ACC.afterKey = function()
	local S = ACC.session
	if not S or S.free then return end
	ACC.writeLastKey({ label = S.name, expired = false })
	ACC.banner("verified", { name = S.name, hideAfter = 3 })
end

-- no key (free version, or nothing): pick the right message
ACC.bannerForFree = function(allowWelcome)
	local last = ACC.readLastKey()
	if last.expired then return ACC.banner("expired", { name = last.label }) end
	local S = ACC.session
	if not (S and S.free) then return ACC.bannerHide() end   -- free version off / relay unreachable: the login window explains
	if allowWelcome then return ACC.banner("welcome", { hideAfter = 300 }) end
	ACC.banner("free")
end

-- ------------------------------------------------------------------ login
-- Nothing is fetched and no egg is listed until a key has been accepted by the relay.
ACC.saveAcc = function(t)
	pcall(function() if writefile then writefile(FX.ACC_FILE, t and HttpService:JSONEncode(t) or "{}") end end)
end
ACC.ERR = {
	badkey = "That key isn't right.", expired = "That key has expired.", revoked = "That key was turned off.",
	inuse = "That key is already used on another Roblox account. Ask staff to free it.", locked = "Too many wrong keys. Try again in 10 minutes.",
	nokey = "Enter your key first.",
}
-- returns ok, errorText, rejected (true = the relay said no, false = it could not be reached)
ACC.signIn = function(k)
	local r = FX.radarFor(k)
	if not r then return false, "That doesn't look like a radar key.", true end
	local was = FX.radar
	FX.radar = r
	local code, d = ACC.call("POST", "/pv/game/signin", { key = k, uid = tostring(LocalPlayer.UserId), name = LocalPlayer.Name })
	if code == 200 and d and d.ok and d.token then
		ACC.token = d.token
		ACC.saveAcc({ key = k, radar = r })
		return true
	end
	FX.radar = was
	if code and d and d.error then return false, ACC.ERR[d.error] or tostring(d.error), true end
	return false, "Can't reach the radar. Try again.", false
end

ACC.startFeed = function()
	ACC.gen = ACC.gen + 1
	local gen = ACC.gen
	task.spawn(function()
		-- 1) fill the list right now over plain HTTP (does not wait for the WebSocket)
		task.spawn(function() pull(false, gen) end)

		-- 2) while the WebSocket is not connected yet, keep pulling so nothing is missed
		if WebSocket and WebSocket.connect then
			task.spawn(function()
				while ACC.live(gen) do
					if not wsLive then pull(true, gen) end
					task.wait(2)
				end
			end)
		end

		-- 3) the WebSocket itself: instant pushes once it is up
		while ACC.live(gen) do
			local hadWS = runWebSocket(gen)
			if not hadWS then runPolling(60, gen) else task.wait(0.3) end
		end
	end)
end

-- returns ok, errorText, rejected   (rejected = the relay said no; false = could not reach it)
-- throws away the current list and stops the running feed (used by logout and when a key replaces the free version)
ACC.resetFeed = function()
	ACC.gen = ACC.gen + 1
	wsLive = false
	for _, a in ipairs(alerts) do removeCard(a) end
	alerts = {}
	sessionEnd = nil
	lastId = 0
	autoDone = {}
	pollPrimed = false
end

-- joins the free feed (no key). Returns ok, errorText like ACC.login
ACC.startFree = function() return ACC.login() end

-- key given: sign in with it. No key: the saved key (if any), otherwise the free version.
-- returns ok, errorText
ACC.login = function(key)
	if not reqFn then return false, "This executor can't make web requests." end
	if key then
		local ok, err = ACC.signIn(key)
		if not ok then return false, err end
	elseif not ACC.token then
		local saved = FX.readAcc()
		if saved and type(saved.key) == "string" and saved.key ~= "" then
			local ok, err, rejected = ACC.signIn(saved.key)
			if not ok then
				if rejected then ACC.saveAcc(nil) end
				ACC.notifyLogin(err)
			end
		end
	end
	local d = ACC.fetch()
	if not d then return false, "Could not reach the server." end
	if ACC.session then ACC.resetFeed() end
	ACC.session = { token = ACC.token or "free", free = nil, unlimited = false, expireClock = os.clock(), name = LocalPlayer.Name }
	ACC.applyStatus(d)
	ACC.checking = false
	ACC.refreshStatus()
	ACC.syncList(d.eggs, false)
	ACC.startFeed()
	return true
end

-- forget = the player pressed Log out (the key is forgotten); otherwise just ask the relay again
ACC.logout = function(reason, forget)
	if reason then warn("[PV Finder] " .. tostring(reason)) end
	if forget then ACC.token = nil; ACC.saveAcc(nil) end
	task.spawn(function()
		local ok = ACC.login()
		if not ok then ACC.session = nil ACC.resetFeed() syncCards() ACC.refreshStatus() end
		if forget and ACC.session then ACC.bannerForFree(false) end
	end)
end
ACC.notifyLogin = function() end
ACC.showLogin = function() end

ACC.say = function(text, bad)
	if ACC.ui then
		ACC.ui.status.Text = text or ""
		ACC.ui.status.TextColor3 = bad and Color3.fromRGB(255, 120, 120) or C.ash
	end
end

ACC.build = function()
	if ACC.ui then return ACC.ui end
	local dim = mk("TextButton", {
		Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = C.black, BackgroundTransparency = 0.2,
		Text = "", AutoButtonColor = false, ZIndex = 40, Visible = false,
	}, body)
	local card = mk("Frame", {
		Size = UDim2.new(1, -28, 0, 190), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, 155), BackgroundColor3 = C.popup,
	}, dim)
	corner(card, 10)
	stroke(card, C.ash, 2)
	local scale = mk("UIScale", { Scale = 0.8 }, card)   -- pop in / pop out
	local ui = { dim = dim, card = card, scale = scale, open = false }
	local function label(size, pos, text, color, font, ts)
		return mk("TextLabel", {
			Size = size, Position = pos, BackgroundTransparency = 1, Text = text, TextColor3 = color,
			Font = font, TextSize = ts, TextXAlignment = Enum.TextXAlignment.Left,
		}, card)
	end
	ui.title = label(UDim2.new(1, -50, 0, 20), UDim2.new(0, 14, 0, 10), "LOGIN", C.white, Enum.Font.GothamBlack, 15)
	ui.sub = label(UDim2.new(1, -28, 0, 16), UDim2.new(0, 14, 0, 32), "", C.ash, Enum.Font.Gotham, 11)
	-- big centered "Logged in as: Name" (only shown while logged in with a key)
	ui.who = mk("TextLabel", {
		Size = UDim2.new(1, -28, 0, 52), Position = UDim2.new(0, 14, 0, 44), BackgroundTransparency = 1, Text = "",
		TextColor3 = C.white, Font = Enum.Font.GothamBlack, TextSize = 22, TextScaled = true, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, Visible = false,
	}, card)
	mk("UITextSizeConstraint", { MaxTextSize = 24, MinTextSize = 12 }, ui.who)
	ui.input = mk("TextBox", {
		Size = UDim2.new(1, -28, 0, 36), Position = UDim2.new(0, 14, 0, 58), BackgroundColor3 = C.box, Text = "",
		PlaceholderText = "Paste your key here", PlaceholderColor3 = C.ash, TextColor3 = C.white,
		Font = Enum.Font.GothamBold, TextSize = 13, ClearTextOnFocus = false,
	}, card)
	corner(ui.input, 6)
	stroke(ui.input, C.line, 1.5)
	ui.btn = mk("TextButton", {
		Size = UDim2.new(1, -28, 0, 36), Position = UDim2.new(0, 14, 0, 102), BackgroundColor3 = C.light,
		Text = "Login", TextColor3 = C.black, Font = Enum.Font.GothamBlack, TextSize = 14,
	}, card)
	corner(ui.btn, 8)
	ui.status = label(UDim2.new(1, -28, 0, 40), UDim2.new(0, 14, 0, 144), "", C.ash, Enum.Font.GothamBold, 11)
	ui.status.TextWrapped = true
	ui.status.TextYAlignment = Enum.TextYAlignment.Top
	local x = mk("TextButton", {
		Size = UDim2.new(0, 26, 0, 22), Position = UDim2.new(1, -36, 0, 8), BackgroundColor3 = C.line,
		Text = "X", TextColor3 = C.white, Font = Enum.Font.GothamBold, TextSize = 12,
	}, card)
	corner(x, 6)
	x.MouseButton1Click:Connect(function() ACC.hideLogin() end)

	local function submit()
		if ACC.busy then return end
		if ACC.session and not ACC.session.free then ACC.logout("Logged out.", true); ACC.hideLogin() return end
		local t = (ui.input.Text or ""):gsub("%s+", "")
		if t == "" then ACC.say("Enter your key first.", true) return end
		ACC.busy = true
		ui.btn.Text = "Checking..."
		ACC.say("Checking key...", false)
		task.spawn(function()
			local ok, err = ACC.login(t)
			ACC.busy = false
			ui.btn.Text = "Login"
			if ok then
				ui.input.Text = ""
				ACC.hideLogin()
				ACC.afterKey()
			else
				ACC.say(err or "Login failed.", true)
			end
		end)
	end
	ui.btn.MouseButton1Click:Connect(submit)
	ui.input.FocusLost:Connect(function(enter) if enter and (not ACC.session or ACC.session.free) then submit() end end)
	ui.items = collect(dim)
	ACC.ui = ui
	return ui
end

ACC.hideLogin = function()
	local ui = ACC.ui
	if not ui or not ui.open then return end
	ui.open = false
	fadeItems(ui.items, 0.16, true, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	tween(ui.scale, 0.18, { Scale = 0.8 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	task.delay(0.2, function()
		if not ui.open then ui.dim.Visible = false end
	end)
end

-- Only opened by the player (STATUS / Login button). Messages that come up while the window is
-- closed (bad saved key, kicked, time ran out, free unreachable) wait in ACC.pending and are shown
-- the next time the player presses Login.
ACC.notifyLogin = function(msg, prefill)
	if ACC.ui and ACC.ui.open then
		ACC.showLogin(msg, prefill)            -- already open: just refresh it in place
	else
		ACC.pending = { msg = msg, prefill = prefill }
	end
end

ACC.showLogin = function(msg, prefill)
	local ui = ACC.build()
	if not ui.open then
		ui.open = true
		ui.dim.Visible = true
		setAlpha(ui.items, true)
		ui.scale.Scale = 0.8
		fadeItems(ui.items, 0.2, false)
		tween(ui.scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	end
	if msg == nil and prefill == nil and ACC.pending then
		msg, prefill = ACC.pending.msg, ACC.pending.prefill
	end
	ACC.pending = nil
	local on = ACC.session ~= nil and not ACC.session.free
	ui.title.Text = on and "ACCOUNT" or "ENTER KEY"
	ui.input.Visible = not on
	ui.btn.Text = on and "Log out" or "Login"
	if prefill and not on then ui.input.Text = prefill end
	if on then
		local S = ACC.session
		ui.sub.Text = ""
		ui.who.Visible = true
		if S.staff then ui.who.Text = "Owner key\nAuto join from the Window works"
		elseif S.unlimited then ui.who.Text = "Logged in\nNo time limit"
		elseif S.name and S.name ~= "" then ui.who.Text = "Logged in as:\n" .. S.name
		else ui.who.Text = "Logged in" end
		ACC.say(S.unlimited and "" or ("Time left: " .. ACC.fmtLeft(S.expireClock - os.clock())), false)
		ui.status.TextXAlignment = Enum.TextXAlignment.Center
		ui.status.TextSize = 14
		ui.status.TextColor3 = C.white
	else
		ui.who.Visible = false
		ui.status.TextXAlignment = Enum.TextXAlignment.Left
		ui.status.TextSize = 11
		local isFree = ACC.session ~= nil and ACC.session.free == true
		ui.sub.Text = isFree and "Free version. Enter your radar key for full access." or "Enter the key you were given."
		local cap = isFree and tonumber(ACC.session.freeMax) or nil
		local capText = (cap and cap > 0 and cap < 1e18) and ("Free: eggs up to $" .. fmt(cap) .. "/s, shown a moment late.") or "Free: shown a moment late."
		if (msg == nil or msg == "") and isFree then ACC.say(capText, false)
		else ACC.say(msg or "", msg ~= nil and msg ~= "") end
	end
end

-- hopper account detected while running: stop every feed and remove the window completely
ACC.killHopper = function() end
-- STATUS: tap to check your access again (e.g. right after you linked your account on Discord)
hubVal.MouseButton1Click:Connect(function()
	if ACC.busy then return end
	ACC.showLogin()
end)

-- ...and only then check the saved key, so no card exists yet to be caught by it
task.spawn(function()
	if CONFIG.DEMO then
		ACC.checking = false
		ACC.session = { token = "demo", unlimited = true, expireClock = 0 }
		ACC.refreshStatus()
		syncCards()
		return runDemo()
	end
	local first = ACC.firstRun()
	ACC.banner("verifying")
	local ok = ACC.login()
	while not ok and not stopped do   -- relay unreachable: keep trying
		ACC.checking = false
		ACC.refreshStatus()
		ACC.bannerHide()
		task.wait(10)
		ok = ACC.login()
	end
	if stopped then return end
	if not ACC.session.free then
		ACC.writeLastKey({ label = LocalPlayer.Name, expired = false })
		ACC.banner("verified", { name = LocalPlayer.Name, hideAfter = 3 })
	else
		ACC.bannerForFree(first)
	end

end)