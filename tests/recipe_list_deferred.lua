-- Run from repository root: lua tests/recipe_list_deferred.lua
-- A mocked scroll box deliberately fires OnDataProviderReassigned synchronously.
local function noop() end
local timers, activity, callbacks, stale = {}, {}, {}, {}
local visible, insideNative, writes, failNext = true, false, 0, false
local failures = 0
local function flush()
	local pending = timers
	timers = {}
	for _, fn in ipairs(pending) do fn() end
end
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
ScrollBoxConstants = { RetainScrollPosition = 1 }
C_TradeSkillUI = { IsTradeSkillLinked = function() return false end, IsTradeSkillGuild = function() return false end }
ScrollUtil = { AddInitializedFrameCallback = noop }
EventRegistry = { RegisterCallback = noop }
CreateFrame = function() return setmetatable({}, { __index = function() return noop end }) end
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
	L = {}, settings = { sortMode = "profit", unlearnedSortMode = "skill" },
	GamepadUI = function() return false end,
	NetCost = function(id) return -id end,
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
assert(writes == 0 and #timers == 1)
flush()
assert(writes == 1 and #timers == 0 and failures == 0)
local rows = current:GetRootNode():GetNodes()
assert(rows[1]:GetData().recipeInfo.recipeID == 4 and rows[2]:GetData().recipeInfo.recipeID == 3)
stale.recipeList()
flush()
assert(writes == 1, "unchanged order should not replace provider")
native(provider(5, 6))
visible = false
flush()
assert(writes == 1 and #timers == 0)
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
assert(writes == 3 and #timers == 0, "guard must recover after setter error")
ns.settings.bankSafeList = true
stale.recipeList()
flush()
assert(writes == 4 and current:GetRootNode():GetNodes()[1]:GetData().recipeInfo.recipeID == 7)
assert(activity[#activity] == "native provider restored")
print("Deferred recipe list regression tests passed")
