-- Run from repository root: lua tests/recipe_list_deferred.lua
-- A mocked scroll box deliberately fires OnDataProviderReassigned synchronously.
local function noop() end
local updates, activity, callbacks, stale = {}, {}, {}, {}
local visible, insideNative, writes, failNext = true, false, 0, false
local failures = 0
local function flush()
	local pending = {}
	for frame, fn in pairs(updates) do pending[frame] = fn end
	for frame, fn in pairs(pending) do fn(frame) end
end
local function queued()
	local n = 0
	for _ in pairs(updates) do n = n + 1 end
	return n
end
ScrollBoxConstants = { RetainScrollPosition = 1 }
C_TradeSkillUI = { IsTradeSkillLinked = function() return false end, IsTradeSkillGuild = function() return false end }
local initialized
ScrollUtil = { AddInitializedFrameCallback = function(_, fn) initialized = fn end }
EventRegistry = { RegisterCallback = noop }
CreateFrame = function()
	return setmetatable({ SetScript = function(self, script, fn)
		if script == "OnUpdate" then updates[self] = fn end
	end }, { __index = function() return noop end })
end
strcmputf8i = function(a, b) return a < b and -1 or a == b and 0 or 1 end
local function node(data)
	local children = {}
	local n = { GetData = function() return data end, GetNodes = function() return children end }
	function n:Insert(childData)
		local child = node(childData)
		children[#children + 1] = child
		return child
	end
	return n
end
function CreateTreeDataProvider()
	local root = node({})
	return { GetRootNode = function() return root end, Insert = function(_, data) return root:Insert(data) end }
end
local function provider(...)
	local p = CreateTreeDataProvider()
	for _, id in ipairs({ ... }) do
		p:Insert({ recipeInfo = { recipeID = id, name = tostring(id), learned = true } })
	end
	return p
end
local scroll = {}
local current = provider(1, 2)
function scroll:GetDataProvider() return current end
function scroll:RegisterCallback(event, fn) callbacks[event] = fn end
function scroll:ForEachFrame() end
function scroll:SetDataProvider(p)
	assert(not insideNative, "provider changed while native callback still active")
	if failNext then failNext = false; error("mock setter failure") end
	writes = writes + 1
	current = p
	callbacks.OnDataProviderReassigned()
end
local function native(p)
	insideNative = true
	current = p
	callbacks.OnDataProviderReassigned()
	insideNative = false
end
local ns = {
	L = {}, settings = { sortMode = "cost", unlearnedSortMode = "skill" },
	GamepadUI = function() return false end,
	NetCost = function(id) return -id end,
	Describe = function(info) return { perSkillUp = -info.recipeID } end,
	SkillContext = function() return {} end,
	AttachRecipePreview = function() return noop end,
	AttachRoute = noop, AttachGear = noop, AttachAuctionSearch = noop, AttachDetailsBar = noop,
	WhenEvent = noop, WhenStale = function(key, fn) stale[key] = fn end,
	DebugListChange = function(message) activity[#activity + 1] = message end,
	core = { SafeCall = function(_, fn)
		local ok = pcall(fn)
		if not ok then failures = failures + 1 end
		return ok
	end },
}
ProfessionsFrame = { professionInfo = {}, CraftingPage = { RecipeList = { ScrollBox = scroll, IsVisible = function() return visible end } } }
assert(loadfile("UI/RecipeList.lua"))("SkillUpForever", ns)
ns.AttachRecipeList()
native(provider(1, 2))
native(provider(3, 4))
stale.recipeList()
assert(writes == 0 and queued() == 1)
flush()
assert(writes == 1 and queued() == 0 and failures == 0)
local rows = current:GetRootNode():GetNodes()
assert(rows[1]:GetData().recipeInfo.recipeID == 4 and rows[2]:GetData().recipeInfo.recipeID == 3)
stale.recipeList()
flush()
assert(writes == 1, "unchanged order should not replace provider")
native(provider(5, 6))
visible = false
flush()
assert(writes == 1 and queued() == 0)
visible = true
stale.recipeList()
flush()
assert(writes == 2)
native(provider(7, 8))
failNext = true
flush()
assert(failures == 1 and writes == 2)
stale.recipeList()
flush()
assert(writes == 3 and queued() == 0, "guard must recover after setter error")
ns.settings.bankSafeList = true
stale.recipeList()
flush()
assert(writes == 4 and current:GetRootNode():GetNodes()[1]:GetData().recipeInfo.recipeID == 7)
assert(activity[#activity] == "native provider restored")
-- Native order already matches the requested sort: no pointless provider swap.
ns.settings.bankSafeList = false
native(provider(10, 9))
stale.recipeList()
assert(queued() == 1)
flush()
assert(writes == 4 and queued() == 0)
-- Repeated purchases can supply several successive native providers before the UI draws.
native(provider(11, 12))
native(provider(13, 14))
native(provider(15, 16))
assert(writes == 4 and queued() == 1)
flush()
assert(writes == 5 and current:GetRootNode():GetNodes()[1]:GetData().recipeInfo.recipeID == 16)
assert(queued() == 0)
-- The new mode must route every refresh to the native-row controller, never SetDataProvider.
local nativeChanges, invalidations, frameChanges = 0, 0, 0
ns.settings.sortGameRows = true
ns.AttachRecipeRows = function()
	return {
		OnProviderChanged = function() nativeChanges = nativeChanges + 1 end,
		OnFrameChanged = function(row)
			assert(row == "native row")
			frameChanges = frameChanges + 1
		end,
		Invalidate = function() invalidations = invalidations + 1 end,
	}
end
ns.AttachRecipeList()
native(provider(17, 18))
stale.recipeList()
flush()
assert(writes == 5 and nativeChanges == 1 and invalidations == 1)
-- A native initialized frame must be queued, not measured or decorated in
-- this callback. A dummy row would fail the old direct decoration path.
initialized(nil, "native row", { GetData = function() error("must not inspect data inside native callback") end })
assert(frameChanges == 1 and writes == 5)
-- Report a transient build failure without altering the saved sort mode.
ns.settings.sortMode = "cost"
ns.Print = noop
ns.SetOption = function() error("sort mode must not be changed on failure") end
ns.ReportRecipeListFailure("mock failure")
assert(ns.settings.sortMode == "cost")
-- The shared plan still exposes sorted native nodes and profit filtering.
local source = provider(20, 19)
local plan = ns.PlanRecipeList(source, ns.SkillContext())
assert(plan.mode == "flat" and plan.learned[1].recipeInfo.recipeID == 20)
assert(plan.nodeByData[plan.learned[1]] == source:GetRootNode():GetNodes()[1])
ns.settings.profitableOnly = true
ns.NetCost = function(id) return id == 20 and -10 or 0 end
plan = ns.PlanRecipeList(source, ns.SkillContext())
assert(#plan.learned == 1 and plan.learned[1].recipeInfo.recipeID == 20)
-- At a cap, no recipe has a per-skill-up value. Keep ordering by actual per-craft
-- profit instead of treating every recipe as an alphabetical tie.
ns.settings.profitableOnly = false
ns.settings.sortMode, ns.settings.unlearnedSortMode = "cost", "cost"
local estimates = {
	[21] = { net = 100, chance = 0 },
	[22] = { net = -300, chance = 0 },
	[23] = { net = -10, chance = 0 },
	[24] = { chance = 0 },
	[25] = { net = 0, chance = 0 },
}
ns.Describe = function(info) return estimates[info.recipeID] end
local capped = provider(21, 24, 23, 22, 25)
local function order(list)
	local ids = {}
	for _, data in ipairs(list) do ids[#ids + 1] = data.recipeInfo.recipeID end
	return table.concat(ids, ",")
end
plan = ns.PlanRecipeList(capped, { capped = true })
assert(order(plan.learned) == "22,23,25,21,24")
-- A costly recipe that can grant skill must still precede the most profitable grey recipe.
estimates[21].perSkillUp, estimates[21].chance = 500, .2
plan = ns.PlanRecipeList(capped, {})
assert(order(plan.learned) == "21,22,23,25,24")
-- Apply the identical fallback to native unlearned rows.
local unknown = CreateTreeDataProvider()
for _, id in ipairs({ 24, 23, 22, 25 }) do
	unknown:Insert({ recipeInfo = { recipeID = id, name = tostring(id), learned = false } })
end
plan = ns.PlanRecipeList(unknown, { capped = true })
assert(order(plan.unlearned) == "22,23,25,24")
print("Deferred recipe list and native-row routing regression tests passed")
