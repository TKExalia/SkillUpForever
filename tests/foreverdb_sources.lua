-- Source display integration: current API, pre-API .78 tables, optional load,
-- and the existing fallback when ForeverDB cannot supply evidence.
local function loadns(ns)
	assert(loadfile("Integrations/ForeverDB.lua"))("SkillUpForever", ns)
	assert(loadfile("Integrations/Sources.lua"))("SkillUpForever", ns)
	return ns.ForeverDBSources
end
local L = setmetatable({}, { __index = function(_, k) return k end })
local source, catalogue, trainerIDs
local queued, changes = {}, 0
C_Timer = { After = function(_, fn) queued[#queued+1] = fn end }
local combat = false
InCombatLockdown = function() return combat end
UnitFactionGroup = function() return "Horde" end
C_Item = { GetItemNameByID = function() return nil end }
C_TradeSkillUI = { GetRecipeSourceText = function() return nil end }
C_Map = {
	GetMapInfo = function(id) return { name = "Zone " .. id } end,
	GetMapPosFromWorldPos = function(continent, vector)
		assert(continent == 1 and vector.x == 100 and vector.y == 200)
		return 7, { GetXY = function() return .3, .4 end }
	end,
}
CreateVector2D = function(x, y) return { x = x, y = y } end
local ns = {
	L = L,
	Readable = function(v) return v end,
	RequestItemData = function() end,
	Changed = function(what) assert(what == "sources"); changes = changes + 1 end,
	LearnSource = function() return source end,
	LearnSourceText = function(s) return (s.kind == "trainer" and "Trainer" or "Recipe item") .. " " .. s.skill end,
	Catalogue = {
		Recipe = function() return catalogue end,
		NPC = function(id) return id == 99 and {name = "Fallback NPC"} or nil end,
		Quest = function() end,
		ItemSources = function() end,
		RecipeTrainers = function() return trainerIDs end,
		Hint = function() return "Install QuestieDB" end,
	},
}
local calls = 0
C_AddOns = { LoadAddOn = function(name) assert(name == "ForeverDB"); calls = calls + 1 end }
local F = loadns(ns)
ns.NearestRecipeTrainer = function() return nil end
local info, ctx = { recipeID = 100 }, { skillLine = 164, modifier = 0 }
local function detail()
	local s, lines = ns.RecipeLearningDetails(info, ctx)
	return s, table.concat(lines, "\n")
end
combat = true
local s, lines = detail()
assert(not s and lines == "Source unknown" and #queued == 0)
combat = false
detail(); detail()
assert(#queued == 1 and calls == 0)
queued[1]()
assert(calls == 1 and changes == 0)
queued = {}
detail()
assert(#queued == 0, "missing optional addon must not repeatedly load")
-- Older installed build: no ForeverDBAPI, exact pattern known from the bundle.
ForeverDB = {
	meta = { build = "2026-12-06" },
	npc = {[1] = {"Vendor"}, [2] = {"Mob"}, [3] = {"Horde trainer"}, [4] = {"Alliance trainer"}},
	obj = {[5] = {"Chest"}}, item = {[200] = {"Old pattern"}, [6] = {"Container"}},
	quest = {[8] = {"Quest reward"}},
	nfac = {[1] = "AH", [3] = "H", [4] = "A"},
	vend = {[200] = {1}}, rew = {[200] = {8}},
	drop = {[200] = {2, 200}}, odrop = {[200] = {5, 500}}, idrop = {[200] = {6, 0}},
	spm = {c1 = {[2] = {250, 500}}, c3 = {[3] = {100, 200}}},
}
source = {kind = "scroll", itemID = 200, skill = 150}
s, lines = detail()
assert(s == source and lines:find("Old pattern", 1, true))
assert(lines:find("Sold by: Vendor (Zone 2 25, 50)", 1, true))
assert(lines:find("Quest: Quest reward", 1, true))
assert(lines:find("Dropped by: Chest", 1, true) and lines:find("Dropped by: Mob", 1, true))
assert(lines:find("Dropped by: Container", 1, true))
assert(F.ItemSources(200).drops[1].chance == .05)
assert(ForeverDB.drop[200][2] == 200, "must not mutate provider tables")
source = {kind = "trainer", skill = 210}; trainerIDs = {4, 3}
s, lines = detail()
assert(lines:find("Trainer: Horde trainer (Horde) (Zone 3 10, 20)", 1, true))
assert(not lines:find("Alliance trainer", 1, true))
-- Current API: recipe/pattern lookup even when the bundled recipe source is absent.
ForeverDB = nil
ForeverDBAPI = {
	VERSION = 1, SCHEMA = 1,
	GetRecipe = function(id) assert(id == 100); return {learnAt = 225, recipeItems = {300}, trainers = {}} end,
	GetSources = function(id) assert(id == 300); return {vendors = {10}, quests = {}, drops = {{source = "c11"}}} end,
	GetNPC = function(id) return {name = id == 10 and "API Vendor" or "API Mob", friendTo = "AH"} end,
	GetItem = function() return {name = "API pattern"} end,
	Spots = function(key)
		if key == "c10" then return {map = {}, world = {{1, 100, 200}}} end
	end,
}
source, trainerIDs = nil, nil
ctx.modifier = 5
s, lines = detail()
assert(s.itemID == 300 and s.skill == 230)
assert(lines:find("API pattern", 1, true))
assert(lines:find("API Vendor (Zone 7 30, 40)", 1, true) and lines:find("API Mob", 1, true))
-- Provider missing or unsupported: preserve the previous catalogue fallback.
ForeverDBAPI.SCHEMA = 2
catalogue = {item = 400, skill = 100, vendors = {99}, drops = {}, quests = {}, world = true}
s, lines = detail()
assert(s.itemID == 400 and lines:find("Fallback NPC", 1, true) and lines:find("World drop", 1, true))
assert(not lines:find("Install QuestieDB", 1, true))
-- Loading succeeds later on a fresh session, and refreshes once.
ForeverDBAPI = nil; catalogue = nil; queued = {}
C_AddOns.LoadAddOn = function(name) assert(name == "ForeverDB"); ForeverDB = {npc = {}} end
F = loadns(ns); ns.NearestRecipeTrainer = function() return nil end
detail(); assert(#queued == 1)
queued[1](); assert(changes == 1)
print("ForeverDB legacy/current source and optional loading regression tests passed")
