-- Run from repository root. The display never selects a native recipe or touches a transaction.
local L = setmetatable({}, { __index = function(_, k) return k end })
local items = { [10] = "Output", [20] = "Reagent", [30] = "Pattern" }
local link = function(id) return items[id] and ("|Hitem:" .. id .. "|h[" .. items[id] .. "]|h") end
local requests = {}
local nativeText, bundled, catalogue, trainer, itemSources, hint
C_Item = {
	GetItemNameByID = function(id) return items[id] end,
	GetItemInfo = function(id) return items[id], link(id) end,
}
C_TradeSkillUI = { GetRecipeSourceText = function() return nativeText end }
C_Map = { GetMapInfo = function() return { name = "Orgrimmar" } end }
local npcs = { [1] = { name = "Vendor", map = 1, x = .24, y = .56 }, [2] = { name = "Trainer", map = 1, x = .5, y = .5 } }
local ns = {
	L = L,
	Readable = function(v) return v end,
	Usable = function(t) return t and not t.forbidden end,
	RequestItemData = function(id) requests[id] = (requests[id] or 0) + 1 end,
	LearnSource = function() return bundled end,
	LearnSourceText = function(s) return (s.kind == "trainer" and "Trainer" or "Recipe item") .. " " .. s.skill end,
	Catalogue = {
		Recipe = function() return catalogue end,
		NPC = function(id) return npcs[id] end,
		Quest = function() return { title = "Quest reward" } end,
		ItemSources = function() return itemSources end,
		Hint = function() return hint end,
	},
	WorldDrops = { [30] = true },
}
assert(loadfile("Integrations/Sources.lua"))("SkillUpForever", ns)
ns.NearestRecipeTrainer = function() return trainer end
assert(loadfile("UI/RecipePreview.lua"))("SkillUpForever", ns)

local info, ctx = { recipeID = 1 }, { modifier = 5 }
local function details()
	local source, lines = ns.RecipeLearningDetails(info, ctx)
	return source, table.concat(lines, "\n")
end
local s, lines = details()
assert(not s and lines == "Source unknown")
hint = "Install provider"
s, lines = details()
assert(lines == "Source unknown", "recipe details must not advertise other addons")
hint = nil
nativeText = "Quest: Native source"
s, lines = details()
assert(not s and lines == nativeText)
info.skillUpUnlearned = { kind = "trainer", skill = 210 }
trainer = 2
s, lines = details()
assert(s == info.skillUpUnlearned and lines:find("Trainer 210", 1, true))
assert(lines:find(nativeText, 1, true) and lines:find("Nearest trainer: Trainer (Orgrimmar", 1, true))
info.skillUpUnlearned, trainer, nativeText = nil, nil, nil
catalogue = { item = 30, skill = 120, vendors = { 1 }, quests = { 2 }, drops = { { 2, 10 } }, world = true }
s, lines = details()
assert(s.itemID == 30 and s.skill == 125 and lines:find("Pattern", 1, true))
assert(lines:find("Sold by: Vendor", 1, true) and lines:find("Quest reward", 1, true))
assert(lines:find("Dropped by: Trainer", 1, true) and lines:find("World drop", 1, true))
catalogue = nil
bundled = { itemID = 30, kind = "scroll", skill = 120 }
itemSources = { vendors = { 1 } }
s, lines = details()
assert(s == bundled and lines:find("Sold by: Vendor", 1, true) and lines:find("World drop", 1, true))
items[30] = nil
s, lines = details()
assert(lines:find("item 30", 1, true) and requests[30] == 1)
details()
assert(requests[30] == 1)
items[30] = "Loaded pattern"
s, lines = details()
assert(lines:find("Loaded pattern", 1, true))

GameTooltip = {}
function GameTooltip:IsOwned(owner) return self.owner == owner end
function GameTooltip:SetOwner(owner, anchor) self.owner = owner; assert(anchor == "ANCHOR_RIGHT") end
function GameTooltip:SetHyperlink(value) self.payload = value end
function GameTooltip:SetItemByID(id) self.payload = id end
function GameTooltip:SetSpellByID(id) self.payload = "spell:" .. id end
function GameTooltip:Show() self.shown = true end
function GameTooltip:Hide() self.shown, self.owner = false, nil end
local clicked
HandleModifiedItemClick = function(value) clicked = value end
local function widget()
	local w = { scripts = {} }
	function w:EnableMouse(v) self.mouse = v end
	function w:SetMouseMotionEnabled(v) self.motion = v end
	function w:RegisterForClicks(...) self.clicks = {...} end
	function w:SetScript(script, fn) self.scripts[script] = fn end
	function w:fire(script) self.scripts[script](self) end
	return w
end
local row, icon = widget(), widget()
row.Button = icon
ns.WirePreviewItem(row)
ns.WirePreviewItem(icon)
assert(icon.mouse and icon.motion and row.mouse)
ns.BindPreviewItem(row, 10, 1)
assert(icon:GetItemID() == 10 and icon:GetItemLink() == link(10) and row.itemLink == link(10))
icon:fire("OnEnter")
assert(GameTooltip:IsOwned(icon) and GameTooltip.shown and GameTooltip.payload == link(10))
icon:fire("OnClick")
assert(clicked == link(10))
row:fire("OnLeave")
assert(GameTooltip.shown, "must not hide another owner's tooltip")
ns.BindPreviewItem(row, 20)
assert(GameTooltip.payload == link(20) and icon:GetItemLink() == link(20))
icon:fire("OnHide")
assert(not GameTooltip.shown)
ns.BindPreviewItem(row, 40)
row:fire("OnEnter")
assert(GameTooltip.payload == 40 and row.itemLink == nil and requests[40] == 1)
clicked = nil
row:fire("OnClick")
assert(not clicked)
ns.BindPreviewItem(row, 40)
assert(requests[40] == 1, "refresh must not request uncached item repeatedly")
items[40] = "Loaded item"
ns.BindPreviewItem(row, 40)
assert(GameTooltip.payload == link(40))
row:fire("OnClick")
assert(clicked == link(40))
ns.BindPreviewItem(row, nil, 99)
assert(GameTooltip.payload == "spell:99" and icon:GetItemID() == nil and icon.itemLink == nil)
ns.BindPreviewItem(row, nil)
assert(not GameTooltip.shown and row.spellID == nil)
GameTooltip.forbidden = true
icon:fire("OnEnter")
assert(not GameTooltip.shown)
print("Unlearned source and preview item interaction regression tests passed")
