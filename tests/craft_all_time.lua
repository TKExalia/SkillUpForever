-- Run from repository root: lua tests/craft_all_time.lua
-- Only hover hooks are installed; the button's crafting action is never touched.
local count, castTime = 40, 45000
local info = { recipeID = 123, learned = true }
local preview, enabled, visible = false, true, true
local hooks = {}
local button = {}
function button:HookScript(script, fn)
	assert(script == "OnEnter" or script == "OnLeave" or script == "OnHide")
	assert(not hooks[script], "must not install duplicate hooks")
	hooks[script] = fn
end
function button:IsEnabled() return enabled end
function button:IsVisible() return visible end
local page = {
	CreateAllButton = button,
	SchematicForm = { GetRecipeInfo = function() return info end },
	GetCraftableCount = function() return count end,
}
local tooltip = {}
function tooltip:SetText(s) self.text = s end
function tooltip:AddLine(s) self.line = s end
function tooltip:Show() self.shown = true end
C_Spell = {
	GetSpellInfo = function(id)
		assert(id == info.recipeID)
		return castTime and {castTime = castTime}
	end,
}
local secret = {}
local ns = {
	Readable = function(v) if v ~= secret then return v end end,
	IsRecipePreviewShown = function() return preview end,
	OwnTooltip = function(owner, anchor)
		assert(owner == button and anchor == "ANCHOR_TOP")
		return tooltip
	end,
	HideOwnedTooltip = function(owner)
		assert(owner == button)
		tooltip.shown = false
	end,
}
assert(loadfile("UI/DetailsBar.lua"))("SkillUpForever", ns)
ns.AttachCraftAllTimeTooltip(nil)
ns.AttachCraftAllTimeTooltip({})
ns.AttachCraftAllTimeTooltip(page)
ns.AttachCraftAllTimeTooltip(page)
local function hover(expected, label)
	tooltip.shown = false
	hooks.OnEnter(button)
	if expected then
		assert(tooltip.shown and tooltip.text == "Estimated total time: " .. expected, tostring(tooltip.text))
		assert(tooltip.line == label)
	else
		assert(not tooltip.shown, "unexpected tooltip for invalid or unavailable batch")
	end
end
hover("30m 00s", "40 crafts")
hooks.OnLeave(button)
assert(not tooltip.shown)
count = 100
hover("1h 15m 00s", "100 crafts")
hooks.OnHide(button)
assert(not tooltip.shown)
count, castTime = 1, 1500
hover("2s", "1 craft")
count, castTime = 3, 1500
hover("5s", "3 crafts")
-- Dynamic count and recipe cast time are read on every hover.
info.recipeID, count, castTime = 456, 20, 3000
hover("1m 00s", "20 crafts")
for _, v in ipairs({0, -1, 1.5, math.huge, 0/0, secret}) do
	count = v
	hover()
end
count = 20
for _, v in ipairs({0, -1000, math.huge, 0/0, secret}) do
	castTime = v
	hover()
end
castTime = nil
hover()
castTime = 3000
enabled = false
hover()
enabled, visible = true, false
hover()
visible, preview = true, true
hover()
preview, info.learned = false, false
hover()
info.learned = true
local old = page.GetCraftableCount
page.GetCraftableCount = function() error("restricted count") end
hover()
page.GetCraftableCount = old
hover("1m 00s", "20 crafts")
info = nil
hover()
print("Craft All time tooltip regression tests passed")
