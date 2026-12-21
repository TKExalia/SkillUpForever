local ForeverCoreHostChunk = function(...) ---@type string, SkillUpNamespace
local _, ns = ...

if ns.broken then
	return
end

-- The recipe tooltip's skill bar on the crafting page itself (#172): the selected recipe's orange, yellow, green
-- and grey thresholds with the pip at your skill, just under the recipe, instead of only on the hover. It draws
-- the tooltip's own bar (ns.CreateSkillBar and ns.LayoutSkillBar) from the same numbers.

-- The details pane stacks the recipe's icon and name, the client's own description slot beneath them, then the
-- reagents header. The bar goes in the name's column, under the name or the tool requirement the client draws
-- below it, so it clears the icon; and it only draws where the client has left it that room above the reagents
-- header, so a wrapped name or a tool line that filled the space keeps it hidden instead of covering anything.
-- A native description takes that space too, and keeps the bar hidden as before (#660, #674).
local BAR_GAP = 6

---@class SkillUpDetailsBar : Frame
---@field bar SkillUpBar
---@field form SkillUpSchematicForm
---@field nativeDescription FontString?

---@type SkillUpDetailsBar?
local frame
---@type integer?
local recipeID
local waitingForLayout = false

---@param description FontString?
---@return boolean
local function DescriptionVisible(description)
	return description ~= nil
		and description.IsShown ~= nil
		and description:IsShown()
		and description.GetText ~= nil
		and (description:GetText() or "") ~= ""
end

-- What the bar draws for a recipe at a skill: its four thresholds and where the player's skill sits on them.
-- Nothing without thresholds, a skill to place, or all four numbers.
---@param t number[]?
---@param skill number?
---@return number[]? thresholds
---@return number? skill
function ns.DetailsBar(t, skill)
	if not t or not skill or not t[1] or not t[2] or not t[3] or not t[4] then
		return nil
	end
	return t, skill
end

-- The recipe whose bar is drawn: the highest learned version of the selected one, as the recipe tooltip draws it.
---@param info TradeSkillRecipeInfo?
---@return integer?
function ns.DetailsBarRecipe(info)
	local recipeInfo = info and (Professions.GetHighestLearnedRecipe(info) or info)
	return recipeInfo and recipeInfo.recipeID or nil
end

-- The client's frame the bar sits under: the tool requirement when the recipe has one, else the recipe's name.
-- Both start at the icon's right edge, so the bar's column clears the icon; both are the client's own frames, so
-- a long name or a missing tool line moves the bar with them.
---@param form SkillUpSchematicForm
---@return FontString?
function ns.DetailsBarAnchor(form)
	local tools = form.RequiredTools
	if tools ~= nil and tools.IsShown ~= nil and tools:IsShown() then
		return tools
	end
	return form.OutputText
end

-- Whether the client leaves the bar its height between that frame's bottom and the reagents header, in the
-- pane's own coordinates. A recipe with no reagents has no header to clear; nil means the client has not laid
-- the pane out yet, so the caller keeps the bar rather than hiding it on a guess.
---@param form SkillUpSchematicForm
---@param anchor FontString
---@param height number
---@return boolean? room
function ns.DetailsBarRoom(form, anchor, height)
	local reagents = form.Reagents
	if reagents == nil or reagents.IsShown == nil or not reagents:IsShown() then
		return true
	end
	if anchor.GetBottom == nil or reagents.GetTop == nil then
		return nil
	end
	local bottom, top = anchor:GetBottom(), reagents:GetTop()
	if bottom == nil or top == nil then
		return nil
	end
	return bottom - top >= height + BAR_GAP
end

-- The native crafting pane can also contain Auctionator's own two-line price display.
-- Hide only its identifiable price strings while our comparison is visible.
local profitPanel
local hiddenPrices = {}
local function RestorePrices()
 for region, alpha in pairs(hiddenPrices) do region:SetAlpha(alpha) end
 wipe(hiddenPrices)
end
local function HideNativePrices(parent, depth)
 if depth > 4 or parent == profitPanel then return end
 for _, region in ipairs({ parent:GetRegions() }) do
  if region.GetText and region.GetAlpha and region.SetAlpha then
   local text = region:GetText()
   if type(text) == "string" then
    local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    local craft = _G.AUCTIONATOR_L_TO_CRAFT_COLON or "To Craft:"
    local profit = _G.AUCTIONATOR_L_PROFIT_COLON or "Profit:"
    local lower = plain:lower()
    if lower:find(craft:lower(), 1, true) == 1 or lower:find(profit:lower(), 1, true) == 1 then
     if hiddenPrices[region] == nil then hiddenPrices[region] = region:GetAlpha() end
     region:SetAlpha(0)
    end
   end
  end
 end
 for _, child in ipairs({ parent:GetChildren() }) do HideNativePrices(child, depth + 1) end
end
local function RefreshProfit()
 if not profitPanel then return end
 local form = frame.form
 if not recipeID or not form:IsVisible() then
  profitPanel:Hide()
  RestorePrices()
  return
 end
 local cost = ns.CraftCost(recipeID)
 profitPanel.text:SetText(ns.CraftProfitText(recipeID, cost))
 profitPanel:SetHeight(profitPanel.text:GetStringHeight() + 8)
 profitPanel:Show()
 HideNativePrices(form, 0)
end

local function Refresh()
	if not frame then
		return
	end
	local form = frame.form
	RefreshProfit()
	if waitingForLayout or not form:IsVisible() then
		frame:Hide()
		return
	end
	local ctx = ns.SkillContext()
	local t, skill = ns.DetailsBar(recipeID and ns.RangeThresholds(ctx, recipeID), ctx and ctx.skill)
	local anchor = ns.DetailsBarAnchor(form)
	if
		t == nil
		or skill == nil
		or not ns.settings.detailsBar
		or DescriptionVisible(frame.nativeDescription)
		or anchor == nil
		or ns.DetailsBarRoom(form, anchor, frame.bar:GetHeight()) == false
	then
		frame:SetShown(false)
		return
	end
	ns.LayoutSkillBar(frame.bar, t, skill)
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -BAR_GAP)
	frame.bar:Show()
	frame:SetShown(true)
end

-- The window's selection is kept even while the bar is hidden, so turning the setting back on draws it again.
---@param _ Frame
---@param info TradeSkillRecipeInfo?
local function OnRecipeSelected(_, info)
	recipeID = ns.DetailsBarRecipe(info)
	Refresh()
end

-- The Crafting page uses GetCraftableCount for both its Create All label
-- and the actual batch. Read that same count on hover rather than parsing
-- the localized label, using the output stack size, or changing the action.
local function CraftAllTime(page)
	local ok, count, castTime = pcall(function()
		local info = ns.Readable(page.SchematicForm:GetRecipeInfo())
		local recipeID = info and ns.Readable(info.recipeID)
		if not recipeID or ns.Readable(info.learned) ~= true then return end
		local amount = ns.Readable(page:GetCraftableCount())
		local spell = ns.Readable(C_Spell.GetSpellInfo(recipeID))
		return amount, spell and ns.Readable(spell.castTime)
	end)
	if not ok or type(count) ~= "number" or type(castTime) ~= "number"
		or count < 1 or count % 1 ~= 0 or castTime <= 0 then
		return nil
	end
	-- SpellInfo reports milliseconds per cast. Round the completed batch up
	-- to a whole second; exclude latency, interruptions and cooldowns.
	local seconds = math.ceil(count * castTime / 1000)
	if seconds ~= seconds or seconds == math.huge then return nil end
	local h = math.floor(seconds / 3600)
	local m = math.floor(seconds / 60) % 60
	local sec = seconds % 60
	local duration = h > 0 and ("%dh %02dm %02ds"):format(h, m, sec)
		or m > 0 and ("%dm %02ds"):format(m, sec)
		or ("%ds"):format(sec)
	return duration, count
end

local timeTooltipButtons = setmetatable({}, { __mode = "k" })
function ns.AttachCraftAllTimeTooltip(page)
	local button = page and page.CreateAllButton
	if not button or timeTooltipButtons[button] then return end
	timeTooltipButtons[button] = true
	-- Use an addon-owned tooltip and passive hover hooks. Do not change the
	-- native click script, recipe selection, button fields or disabled tooltip.
	button:HookScript("OnEnter", function(self)
		if not self:IsEnabled() or not self:IsVisible() or ns.IsRecipePreviewShown() then return end
		local duration, count = CraftAllTime(page)
		if not duration then return end
		local tooltip = ns.OwnTooltip(self, "ANCHOR_TOP")
		tooltip:SetText("Estimated total time: " .. duration)
		tooltip:AddLine(("%d %s"):format(count, count == 1 and "craft" or "crafts"))
		tooltip:Show()
	end)
	button:HookScript("OnLeave", ns.HideOwnedTooltip)
	button:HookScript("OnHide", ns.HideOwnedTooltip)
end

-- Parent the bar to the schematic so it shares the native recipe's visibility when the preview replaces it.
-- Its anchors follow the client's name and reagents.
function ns.AttachDetailsBar()
	local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
	---@cast page SkillUpCraftingPage
	local form = page and page.SchematicForm
	ns.AttachCraftAllTimeTooltip(page)
	if frame or not form then
		return
	end
	local details = CreateFrame("Frame", nil, form) --[[@as SkillUpDetailsBar]]
	details.form = form
	details.nativeDescription = form.Description
	details.bar = ns.LayoutSkillBar(ns.CreateSkillBar(), { 1, 26, 41, 56 }, 1)
	details:SetSize(250, details.bar:GetHeight())
	details.bar:SetParent(details)
	details.bar:ClearAllPoints()
	details.bar:SetPoint("TOPLEFT", details, "TOPLEFT")
	details:Hide()
	frame = details
 profitPanel = CreateFrame("Frame", nil, form)
 profitPanel:SetPoint("BOTTOMLEFT", form, "BOTTOMLEFT", 8, 72)
 profitPanel:SetPoint("BOTTOMRIGHT", form, "BOTTOMRIGHT", -8, 72)
 profitPanel:SetFrameLevel(form:GetFrameLevel() + 5)
 profitPanel.text = profitPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
 profitPanel.text:SetPoint("TOPLEFT", profitPanel, "TOPLEFT", 0, -4)
 profitPanel.text:SetPoint("TOPRIGHT", profitPanel, "TOPRIGHT", 0, -4)
 profitPanel.text:SetJustifyH("LEFT")
 profitPanel:Hide()
	EventRegistry:RegisterCallback("ProfessionsRecipeListMixin.Event.OnRecipeSelected", OnRecipeSelected, details)
	local function SyncSelection()
		local info = form.GetRecipeInfo and form:GetRecipeInfo()
		OnRecipeSelected(details, info)
	end
	local function RefreshAfterLayout()
		if waitingForLayout then
			return
		end
		waitingForLayout = true
		details:Hide()
		C_Timer.After(0, function()
			waitingForLayout = false
			SyncSelection()
		end)
	end
	-- The child is still marked shown when an ancestor closes. Clear it before the next open can
	-- display the previous bar, and read the new recipe once Blizzard has laid out its pane.
	form:HookScript("OnHide", function()
		recipeID = nil
		details:Hide()
        profitPanel:Hide()
        RestorePrices()
	end)
	form:HookScript("OnShow", RefreshAfterLayout)
	ns.WhenEvent("TRADE_SKILL_SHOW", RefreshAfterLayout)
	ns.WhenStale("detailsBar", Refresh)
	SyncSelection()
end

end local _, ForeverCoreHostNs = ... if type(ForeverCoreHostNs) == "table" and type(ForeverCoreHostNs.ForeverCoreHostChunks) == "table" then local chunks = ForeverCoreHostNs.ForeverCoreHostChunks chunks[#chunks + 1] = ForeverCoreHostChunk else return ForeverCoreHostChunk(...) end
