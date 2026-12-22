local ForeverCoreHostChunk = function(...)
local _, ns = ...
if ns.broken then return end

-- Optional source-only adapter. Prefer the documented schema-1 API, but
-- 2026.12.06.78 (used before the API existed) exposes these raw tables.
-- Read data in place; never bundle, write to, or require ForeverDB.
local F = {}
ns.ForeverDBSources = F
local queued, attempted = false, false

local function Provider()
	local api, raw = _G.ForeverDBAPI, _G.ForeverDB
	if type(api) == "table" and api.VERSION == 1 and api.SCHEMA == 1 then return api, raw end
	if type(raw) == "table" and (not raw.meta or not raw.meta.schema or raw.meta.schema == 1) then
		return nil, raw
	end
	-- Loading a sizeable optional addon inside a recipe-list callback is undesirable.
	-- Schedule it once, out of combat, then let the normal invalidation redraw.
	if not queued and not attempted and C_Timer and C_Timer.After
		and not (InCombatLockdown and InCombatLockdown()) then
		local load = C_AddOns and C_AddOns.LoadAddOn or LoadAddOn
		if load then
			queued = true
			C_Timer.After(0, function()
				queued = false
				if InCombatLockdown and InCombatLockdown() then return end
				attempted = true
				if type(_G.ForeverDB) ~= "table" and type(_G.ForeverDBAPI) ~= "table" then
					pcall(load, "ForeverDB")
				end
				if type(_G.ForeverDB) == "table" or type(_G.ForeverDBAPI) == "table" then
					ns.Changed("sources")
				end
			end)
		end
	end
end

local function Call(api, method, ...)
	if api and type(api[method]) == "function" then
		local ok, result = pcall(api[method], ...)
		if ok and type(result) == "table" then return result end
	end
end

local function Row(raw, field, key)
	local rows = raw and raw[field]
	return type(rows) == "table" and rows[key] or nil
end

local function List(value)
	return type(value) == "table" and value or {}
end

function F.Recipe(spellID)
	local api = Provider()
	-- Older builds lack a published recipe-to-pattern index; use the addon
	-- bundle's exact spell/pattern relation in that case.
	return Call(api, "GetRecipe", spellID)
end

function F.ItemSources(itemID)
	local api, raw = Provider()
	local found = Call(api, "GetSources", itemID)
	if found then return found end
	if not raw then return nil end
	local vendors, quests = Row(raw, "vend", itemID), Row(raw, "rew", itemID)
	local drops = {}
	for _, kind in ipairs({ {"drop", "c"}, {"odrop", "o"}, {"idrop", "i"} }) do
		local pairs = List(Row(raw, kind[1], itemID))
		for i = 1, #pairs - 1, 2 do
			local id, rate = tonumber(pairs[i]), tonumber(pairs[i + 1])
			if id and id > 0 then
				drops[#drops + 1] = { source = kind[2] .. id, chance = rate and rate > 0 and rate / 10000 or nil }
			end
		end
	end
	table.sort(drops, function(a, b)
		local ac, bc = a.chance or -1, b.chance or -1
		return ac == bc and a.source < b.source or ac > bc
	end)
	if not vendors and not quests and #drops == 0 then return nil end
	return { vendors = List(vendors), quests = List(quests), drops = drops }
end

local METHODS = { c = "GetNPC", o = "GetObject", i = "GetItem", q = "GetQuest" }
local TABLES = { c = "npc", o = "obj", i = "item", q = "quest" }
local function Position(api, raw, key)
	local spots = Call(api, "Spots", key)
	local maps = spots and spots.map or Row(raw, "spm", key)
	local bestMap, bestX, bestY
	for map, xy in pairs(List(maps)) do
		if type(map) == "number" and type(xy) == "table" and type(xy[1]) == "number"
			and type(xy[2]) == "number" and xy[1] >= 0 and xy[1] <= 1000
			and xy[2] >= 0 and xy[2] <= 1000 and (not bestMap or map < bestMap) then
			bestMap, bestX, bestY = map, xy[1] / 1000, xy[2] / 1000
		end
	end
	-- The public API documents world groups as {continent, x, y, ...}.
	-- Don't guess the layout of older raw world data.
	if not bestMap and spots and C_Map and C_Map.GetMapPosFromWorldPos and CreateVector2D then
		for _, group in ipairs(List(spots.world)) do
			if type(group) == "table" and type(group[1]) == "number" and type(group[2]) == "number" and type(group[3]) == "number" then
				local ok, map, pos = pcall(C_Map.GetMapPosFromWorldPos, group[1], CreateVector2D(group[2], group[3]))
				if ok and map and pos then
					bestMap, bestX, bestY = map, pos:GetXY()
					break
				end
			end
		end
	end
	if bestMap and C_Map and C_Map.GetMapInfo then
		local info = C_Map.GetMapInfo(bestMap)
		if info and info.name and bestX and bestY then
			return string.format("%s %.0f, %.0f", info.name, bestX * 100, bestY * 100)
		end
	end
end

function F.Entity(key)
	if type(key) ~= "string" then return nil end
	local kind, id = key:match("^([coiq])(%d+)$")
	if not kind then return nil end
	id = tonumber(id)
	local api, raw = Provider()
	local record = Call(api, METHODS[kind], id)
	local old = Row(raw, TABLES[kind], id)
	local name = record and (record.name or record.title) or type(old) == "table" and old[1]
	if type(name) ~= "string" or name == "" then return nil end
	local side = kind == "c" and (record and record.friendTo or Row(raw, "nfac", id))
	local location = (kind == "c" or kind == "o") and Position(api, raw, key) or nil
	return { name = name, location = location, side = side }
end

end local _, ForeverCoreHostNs = ... if type(ForeverCoreHostNs) == "table" and type(ForeverCoreHostNs.ForeverCoreHostChunks) == "table" then local chunks = ForeverCoreHostNs.ForeverCoreHostChunks chunks[#chunks + 1] = ForeverCoreHostChunk else return ForeverCoreHostChunk(...) end
