local ForeverCoreHostChunk = function(...) ---@type string, SkillUpNamespace
local _, ns = ...

if ns.broken then
	return
end
local L = ns.L
---@type SkillUpRecipeList
local recipeList

---@type fun(row: SkillUpRecipeRow, data?: SkillUpRecipeNodeData)
local bindPreview
local recipeRows

---@param recipeID integer
---@return integer
local function CraftableCount(recipeID)
	return ns.Readable(C_TradeSkillUI.GetCraftableCount(recipeID)) or 0
end

-- The native count starts where the label ends. Fit both before offering the remaining space to our text: the
-- full text, else the short one, else none, so the recipe name is never cut for it.
---@param row SkillUpRecipeRow
---@param text FontString
---@param full string?
---@param short string?
---@param color ColorMixin?
local function FitLabel(row, text, full, short, color, priority)
	local locked = row.LockedIcon:IsShown()
	---@type Region
	local anchor = row
	local inset, right = 4, row:GetRight()
	if locked then
		anchor, inset, right = row.LockedIcon, 2, row.LockedIcon:GetLeft()
	end
	local left = row.Label:GetLeft()
	if not (left and right) then
		text:Hide()
		return
	end
	local count = row.Count:IsShown() and row.Count:GetStringWidth() or 0
	local available = right - inset - left - count
	local nameSpace = available
	if priority and short then
		text:SetText(full or short)
		local fullWidth = text:GetUnboundedStringWidth()
		if available - fullWidth - 4 < 40 then
			text:SetText(short)
		end
		nameSpace = math.max(1, available - text:GetUnboundedStringWidth() - 4)
	end
	local nameWidth = math.max(1, math.min(row.Label:GetUnboundedStringWidth(), nameSpace))
	if row.Label:GetWidth() ~= nameWidth then
		row.Label:SetWidth(nameWidth)
	end
	local remaining = available - nameWidth - 4 + 0.5
	if not full or remaining <= 0 then
		text:Hide()
		return
	end
	text:SetText(full)
	-- Measure the natural text every time, including when the row is recycled (#979).
	local width = text:GetUnboundedStringWidth()
	if width > remaining and short then
		text:SetText(short)
		width = text:GetUnboundedStringWidth()
	end
	if width > remaining then
		text:Hide()
		return
	end
	text:ClearAllPoints()
	text:SetPoint("RIGHT", anchor, locked and "LEFT" or "RIGHT", -inset, 0)
	text:SetTextColor((color or HIGHLIGHT_FONT_COLOR):GetRGB())
	text:Show()
end

-- Our row text, keyed by the client's row rather than stored on it: a field an addon writes into a Blizzard
-- frame is a taint risk on that frame's own click path (#350), and the recipe row is the frame the player
-- clicks. A weak key lets a released row be collected.
---@type table<SkillUpRecipeRow, FontString>
local rowTexts = setmetatable({}, { __mode = "k" })
local tooltipWired = setmetatable({}, { __mode = "k" })

-- Optional visuals use the crafted item (never the recipe scroll or spell icon). Keep all native
-- frame bookkeeping external, and don't ask for any item data when both options are disabled.
local ITEM_ICON_SIZE, ITEM_ICON_GAP = 14, 4
local rowAppearance = setmetatable({}, { __mode = "k" })
local appearanceRequests = {}

local function RecipeAppearance(recipeID)
	if not recipeID or not (ns.settings.showRowItemQuality or ns.settings.showRowItemIcon) then
		return
	end
	local output = ns.RecipeOutput(recipeID)
	local itemID = output and output.itemID
	if not itemID then return end
	local icon, quality, color
	if ns.settings.showRowItemIcon then
		icon = ns.Readable(C_Item.GetItemIconByID(itemID))
	end
	if ns.settings.showRowItemQuality then
		quality = ns.Readable(C_Item.GetItemQualityByID(itemID))
		-- Preserve Blizzard's normal/disabled name color for common items, including unlearned recipes.
		if quality ~= nil and quality ~= 1 then
			color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
		end
	end
	if ((ns.settings.showRowItemIcon and not icon) or (ns.settings.showRowItemQuality and quality == nil))
		and not appearanceRequests[itemID] then
		appearanceRequests[itemID] = "pending"
		ns.RequestItemData(itemID)
	end
	return icon, color
end

-- Returns the space reserved before the label and whether its anchor changed. Both native and
-- addon-owned rows already have a LEFT label anchor; leave all other native regions unchanged.
function ns.ApplyRecipeRowAppearance(row, recipeID, native)
	local icon, color = RecipeAppearance(recipeID)
	local state = rowAppearance[row]
	if not (state or icon or color) or not row.Label then return 0, false end
	if not state then
		state = {}
		rowAppearance[row] = state
	end
	local label = row.Label
	local changed = false
	if icon and not state.iconShown then
		local point, relative, relativePoint, x, y = label:GetPoint(1)
		if point == "LEFT" then
			if not state.icon then
				state.icon = row:CreateTexture(nil, "ARTWORK")
				state.icon:SetSize(ITEM_ICON_SIZE, ITEM_ICON_SIZE)
			end
			state.anchor = { point, relative, relativePoint, x, y }
			state.icon:ClearAllPoints()
			state.icon:SetPoint(point, relative, relativePoint, x, y)
			label:SetPoint(point, relative, relativePoint, x + ITEM_ICON_SIZE + ITEM_ICON_GAP, y)
			state.iconShown = true
			changed = true
		end
	elseif not icon and state.iconShown then
		label:SetPoint(unpack(state.anchor))
		state.icon:Hide()
		state.iconShown = false
		changed = true
	end
	if state.iconShown then
		if state.texture ~= icon then
			state.icon:SetTexture(icon)
			state.texture = icon
		end
		state.icon:Show()
	end

	-- Only tint the name; never change Blizzard's skill arrows, count, or SkillUp's summary.
	-- Native hover uses the client's highlight color, restored to rarity by our existing leave hook.
	if color then
		if not native or not row:IsMouseOver() then
			label:SetTextColor(color.r, color.g, color.b)
		end
	elseif state.color and recipeID then
		local default = native and (row:IsMouseOver() and HIGHLIGHT_FONT_COLOR or row:GetLabelColor()) or GRAY_FONT_COLOR
		label:SetTextColor(default:GetRGB())
	end
	state.color = color
	return state.iconShown and ITEM_ICON_SIZE + ITEM_ICON_GAP or 0, changed
end

local function RestoreRarityAfterHover(row)
	local state = rowAppearance[row]
	local color = state and state.color
	if color and ns.settings.showRowItemQuality then
		row.Label:SetTextColor(color.r, color.g, color.b)
	end
end

---@param row SkillUpRecipeRow
---@param elementData SkillUpTreeNode
local function DecorateRow(row, elementData)
	local data = elementData and elementData:GetData()
	bindPreview(row, data)
	local info = data and data.recipeInfo
	if not info then
		ns.ApplyRecipeRowAppearance(row, nil, true)
		return
	end
	if not tooltipWired[row] then
		row:HookScript("OnLeave", function(self)
			ns.HideOwnedTooltip(self)
			RestoreRarityAfterHover(self)
		end)
		row:HookScript("OnHide", ns.HideOwnedTooltip)
		tooltipWired[row] = true
	end

	local recipeInfo = Professions.GetHighestLearnedRecipe(info) or info
	local entry = recipeInfo.skillUpUnlearned
	local iconSpace, iconChanged = ns.ApplyRecipeRowAppearance(row, recipeInfo.recipeID, true)

	-- The client's own count says how many the bags can make; give it the parentheses the list reads better
	-- with, and keep it whether or not our row text is on.
	local count = not entry and CraftableCount(recipeInfo.recipeID) or 0
	if count > 0 then
		row.Count:SetFormattedText(" (%d) ", count)
		row.Count:Show()
	else
		row.Count:Hide()
	end

	local text = rowTexts[row]
	if not text then
		text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight_NoShadow")
		text:SetJustifyH("RIGHT")
		rowTexts[row] = text
	end
	-- A recipe SkillUp added sits under the Unlearned divider, which already says it is not learned: its text is
	-- where and at what skill it is learned, grey regardless of the optional rarity tint on the name.
	if entry then
		if not ns.settings.showRowText then
			if iconSpace > 0 or iconChanged then FitLabel(row, text) else text:Hide() end
		elseif ns.settings.showRowPrices then
			local d = ns.Describe(recipeInfo, ns.SkillContext())
			local amount = d.net
			if ns.settings.unlearnedSortMode == "cost" then
				amount = d.perSkillUp or d.net
			end
			local profit = amount ~= nil and ns.FormatRowProfit(d, amount) or "|cffaaaaaaN/A|r"
			local chance = d.chance and ns.FormatRow(d, true)
			local summary = chance and (chance .. " · " .. profit) or profit
			FitLabel(row, text, ns.LearnSourceText(entry) .. " · " .. summary, summary, GRAY_FONT_COLOR, true)
		else
			FitLabel(row, text, ns.LearnSourceText(entry), nil, GRAY_FONT_COLOR)
		end
		-- Keep Blizzard's selection script off for these partial records. The addon-owned preview button handles
		-- clicks; the row can still raise its tooltip when the button is hidden.
		row:EnableMouse(false)
		row:SetMouseMotionEnabled(true)
		return
	end
	if not recipeRows then row:EnableMouse(true) end
	if not ns.settings.showRowText then
		if iconSpace > 0 or iconChanged then FitLabel(row, text) else text:Hide() end
		return
	end
	local d = ns.Describe(recipeInfo, ns.SkillContext())
	if ns.settings.showRowPrices then
		local amount = d.net
		if not info.learned and ns.settings.unlearnedSortMode == "cost" then
			amount = d.perSkillUp or d.net
		elseif (info.learned and ns.settings.sortMode or ns.settings.unlearnedSortMode) ~= "profit" and ns.settings.rowCost == "skillup" and d.perSkillUp ~= nil then
			amount = d.perSkillUp or d.net
		end
		local profit = amount ~= nil and ns.FormatRowProfit(d, amount) or "|cffaaaaaaN/A|r"
		local chance = ns.settings.showRowChance and d.chance and ns.FormatRow(d, true)
		FitLabel(row, text, chance and (chance .. L[" · "] .. profit) or profit, profit, ns.RowColor(d), true)
	else
		local full = ns.FormatRow(d)
		FitLabel(row, text, full, full, ns.RowColor(d), true)
	end
end

ns.DecorateRecipeRow = DecorateRow

-- Redraws the rows on screen from what they hold. A settings, price or profession change used to rebuild
-- the list through the crafting page's Init, which wrote Blizzard's recipe selection and schematic from
-- addon code: the craft path reads that state, so a potion or conversion could be refused until /reload
-- (#350). Nothing here changes the client's selection.
local function Redecorate()
	if not (recipeList and recipeList.ScrollBox and recipeList.ScrollBox.ForEachFrame) then
		return
	end
	recipeList.ScrollBox:ForEachFrame(function(row, elementData)
		if elementData and elementData.GetData then
			DecorateRow(row, elementData)
		end
	end)
end

---@type table<string, SkillUpSortKey>
local SORT_KEYS = {
	skill = function(recipeInfo, ctx)
		local t = ns.RangeThresholds(ctx, recipeInfo.recipeID)
		return t and t[1] or math.huge
	end,
	-- Trainers teach recipes in the order of the skill they need, so the highest range start is the one
	-- learned most recently (#486). The start is where a recipe can first be learned, not the client's
	-- placeholder first threshold (#519).
	newest = function(recipeInfo, ctx)
		local t = ns.RangeThresholds(ctx, recipeInfo.recipeID)
		return t and -t[1] or math.huge
	end,
	chance = function(recipeInfo, ctx)
		local chance = ns.Describe(recipeInfo, ctx).chance
		return chance and -chance or math.huge
	end,
	profit = function(recipeInfo)
		return ns.NetCost(recipeInfo.recipeID) or math.huge
	end,
	cost = function(recipeInfo, ctx)
		local d = ns.Describe(recipeInfo, ctx)
		-- Skill-up candidates always come first. When a recipe cannot grant a point,
		-- sort by its known per-craft net cost instead of alphabetizing it.
		if d.perSkillUp ~= nil then
			return d.perSkillUp
		end
		return math.huge, d.net or math.huge
	end,
}

-- One failure is said once, not on every redraw.
local warned = false
-- A sorted list goes into the client's own recipe list, so a click there is the client's own row click: it
-- selects through Blizzard's code from the player's hardware event, in one click. Nothing else selects cleanly on
-- this client: C_TradeSkillUI.OpenRecipe closes an open Professions window, and selecting from addon code taints
-- the craft path (#350, #840). Default puts the client's provider back in place, never through Init.
local replacing = false
---@type SkillUpTreeProvider?
local nativeProvider
---@type table<SkillUpTreeProvider, true>
local builtProviders = setmetatable({}, { __mode = "k" })
---@type table<integer, true>
local pendingLevels = {}
local pendingSlots = {}

---@param node SkillUpTreeNode
---@param learned SkillUpRecipeNodeData[]
---@param unlearned SkillUpRecipeNodeData[]
---@param seen table<integer, boolean>
local function CollectRecipes(node, learned, unlearned, seen, nodeByData, collapsedData, inCollapsed)
	for _, child in ipairs(node:GetNodes()) do
		local data = child:GetData()
		local info = data.recipeInfo
		if not info then
			local childCollapsed = inCollapsed or (child.IsCollapsed ~= nil and child:IsCollapsed() == true)
			CollectRecipes(child, learned, unlearned, seen, nodeByData, collapsedData, childCollapsed)
		elseif not info.favoritesInstance and not seen[info.recipeID] then
			seen[info.recipeID] = true
			-- The client's own node data goes into the sorted provider: a table of ours would be the addon's,
			-- and the selection keeps it for the craft path to read (#350).
			local list = info.learned and learned or unlearned
			list[#list + 1] = data
			if nodeByData then
				nodeByData[data] = child
			end
			if collapsedData and inCollapsed then
				collapsedData[data] = true
			end
		end
	end
end

-- The client's recipe search is a case-insensitive name filter, which it applies to its own rows before
-- handing us a provider. A bundled recipe the client does not list never reaches that filter, so it has to
-- pass the same test here or every search would leave it in the list.
---@param name string
---@param search string?
---@return boolean
local function MatchesSearch(name, search)
	if not search or search == "" then
		return true
	end
	return strfind(strlower(name), strlower(search), 1, true) ~= nil
end

-- Read the output, not the scroll that teaches the recipe. An active level range needs a known output level:
-- an uncached item cannot match yet, and ITEM_DATA_LOAD_RESULT refilters the list when the client has it.
---@param recipeID integer
---@param minimum number
---@param maximum number
---@return boolean
local function MatchesItemLevel(recipeID, minimum, maximum)
	if minimum == 0 and maximum == 0 then
		return true
	end
	local recipe = ns.RecipeData[recipeID]
	local output = recipe and recipe.output
	local level
	if output then
		local _, _, _, itemLevel = C_Item.GetItemInfo(output.itemID)
		level = itemLevel
		if not level then
			pendingLevels[output.itemID] = true
			ns.RequestItemData(output.itemID)
		end
	end
	return level ~= nil and level >= minimum and level <= maximum
end

---@param entry SkillUpUnlearnedRecipe
---@param ctx SkillUpContext
---@return boolean
local function CanGainSkill(entry, ctx)
	if ctx.capped then
		return false
	end
	local thresholds = ns.RangeThresholds(ctx, entry.recipeID, entry.thresholds)
	local chance = ns.Model.Chance(thresholds, ctx.skill)
	return chance ~= nil and chance > 0
end

-- The row data for one recipe the bundle knows this character has not learned.
---@param entry SkillUpUnlearnedRecipe
---@return TradeSkillRecipeInfo
local function UnlearnedInfo(entry)
	-- A row draws only these fields; the client's full recipe record needs data this recipe has never loaded.
	---@diagnostic disable-next-line: missing-fields
	return {
		recipeID = entry.recipeID,
		name = entry.name,
		learned = false,
		canSkillUp = false,
		skillUpUnlearned = entry,
	} --[[@as TradeSkillRecipeInfo]]
end

-- The bundled recipes missing from the client's list that pass the client's own filters, in the order
-- ns.UnlearnedRecipes sorted them. A recipe the client does not list has no node data of its own, so its row gets
-- our wrapper around it.
---@param seen table<integer, boolean>
---@param ctx SkillUpContext
---@return SkillUpRecipeNodeData[]
local function HasMaterials(recipeID)
 local reagents = ns.Reagents(recipeID)
 if not reagents then return false end
 local required = {}
 for _, reagent in ipairs(reagents) do
  required[reagent.itemID] = (required[reagent.itemID] or 0) + reagent.quantity
 end
 for itemID, quantity in pairs(required) do
  local count = ns.Readable(C_Item.GetItemCount(itemID, true))
  if type(count) ~= "number" or count < quantity then return false end
 end
 return true
end

-- Blizzard's slot menu exposes the localized names for this profession's
-- available filter indices (not fixed inventory slot IDs). Read exactly the
-- checkbox state the menu uses; a checked entry is NOT filtered out.
local function SelectedSlots()
	local api = C_TradeSkillUI
	if not (api.GetAllFilterableInventorySlotsCount and api.GetFilterableInventorySlotName
		and api.IsInventorySlotFiltered) then return nil end
	local count = ns.Readable(api.GetAllFilterableInventorySlotsCount())
	if type(count) ~= "number" or count < 1 then return nil end
	local selected, restricted = {}, false
	for index = 1, count do
		local filtered = ns.Readable(api.IsInventorySlotFiltered(index))
		if filtered == true then
			restricted = true
		elseif filtered == false then
			local name = ns.Readable(api.GetFilterableInventorySlotName(index))
			if type(name) == "string" then selected[name] = true end
		end
	end
	-- nil means no restriction; an empty table means every slot is unchecked.
	return restricted and selected or nil
end

-- Equipment locations are locale-independent. Match their normal slot
-- labels (including alternate inventory-type labels and English fallbacks)
-- against the names returned by the native filter for this profession.
local slotNames = {
	head = {"INVTYPE_HEAD", "HEADSLOT", "Head"},
	neck = {"INVTYPE_NECK", "NECKSLOT", "Neck"},
	shoulder = {"INVTYPE_SHOULDER", "SHOULDERSLOT", "Shoulder", "Shoulders"},
	back = {"INVTYPE_CLOAK", "BACKSLOT", "Back", "Cloak"},
	chest = {"INVTYPE_CHEST", "INVTYPE_ROBE", "CHESTSLOT", "Chest"},
	shirt = {"INVTYPE_BODY", "SHIRTSLOT", "Shirt"},
	tabard = {"INVTYPE_TABARD", "TABARDSLOT", "Tabard"},
	waist = {"INVTYPE_WAIST", "WAISTSLOT", "Waist"},
	legs = {"INVTYPE_LEGS", "LEGSSLOT", "Legs"},
	feet = {"INVTYPE_FEET", "FEETSLOT", "Feet"},
	wrist = {"INVTYPE_WRIST", "WRISTSLOT", "Wrist"},
	hands = {"INVTYPE_HAND", "HANDSSLOT", "Hands"},
	finger = {"INVTYPE_FINGER", "FINGER0SLOT", "FINGER1SLOT", "Finger"},
	trinket = {"INVTYPE_TRINKET", "TRINKET0SLOT", "TRINKET1SLOT", "Trinket"},
	main = {"INVTYPE_WEAPONMAINHAND", "MAINHANDSLOT", "Main Hand"},
	off = {"INVTYPE_WEAPONOFFHAND", "SECONDARYHANDSLOT", "Off Hand"},
	ranged = {"INVTYPE_RANGED", "RANGEDSLOT", "Ranged"},
	bag = {"INVTYPE_BAG", "INVTYPE_QUIVER", "Bag"},
	ammo = {"INVTYPE_AMMO", "AMMOSLOT", "Ammo"},
	created = {"TRADESKILL_FILTER_CREATED_ITEMS", "INVTYPE_NON_EQUIP", "Created Items"},
}
local equipSlots = {
	INVTYPE_HEAD = {"head"}, INVTYPE_NECK = {"neck"}, INVTYPE_SHOULDER = {"shoulder"},
	INVTYPE_CLOAK = {"back"}, INVTYPE_CHEST = {"chest"}, INVTYPE_ROBE = {"chest"},
	INVTYPE_BODY = {"shirt"}, INVTYPE_TABARD = {"tabard"}, INVTYPE_WAIST = {"waist"},
	INVTYPE_LEGS = {"legs"}, INVTYPE_FEET = {"feet"}, INVTYPE_WRIST = {"wrist"},
	INVTYPE_HAND = {"hands"}, INVTYPE_FINGER = {"finger"}, INVTYPE_TRINKET = {"trinket"},
	INVTYPE_WEAPON = {"main", "off"}, INVTYPE_2HWEAPON = {"main"}, INVTYPE_WEAPONMAINHAND = {"main"},
	INVTYPE_WEAPONOFFHAND = {"off"}, INVTYPE_SHIELD = {"off"}, INVTYPE_HOLDABLE = {"off"},
	INVTYPE_RANGED = {"ranged"}, INVTYPE_RANGEDRIGHT = {"ranged"}, INVTYPE_THROWN = {"ranged"},
	INVTYPE_RELIC = {"ranged"}, INVTYPE_BAG = {"bag"}, INVTYPE_QUIVER = {"bag"},
	INVTYPE_AMMO = {"ammo"}, INVTYPE_NON_EQUIP = {"created"}, [""] = {"created"},
}
local function OutputEquipLocation(itemID)
	if C_Item.GetItemInfoInstant then
		local id, _, _, equip = C_Item.GetItemInfoInstant(itemID)
		equip = ns.Readable(equip)
		if ns.Readable(id) and type(equip) == "string" then return equip end
	end
	if C_Item.GetItemInfo then
		local equip = ns.Readable((select(9, C_Item.GetItemInfo(itemID))))
		if type(equip) == "string" then return equip end
	end
end

local function MatchesSlot(recipeID, selected)
	if not selected then return true end
	if not next(selected) then return false end
	-- Use the product, never the schematic item which teaches it. If its
	-- equip location is not known, do not let an unrelated recipe through.
	local output = ns.RecipeOutput(recipeID)
	local itemID = output and output.itemID
	if not itemID then return false end
	local equip = OutputEquipLocation(itemID)
	if equip == nil then
		if not pendingSlots[itemID] then
			pendingSlots[itemID] = true
			ns.RequestItemData(itemID)
		end
		return false
	end
	for _, slot in ipairs(equipSlots[equip] or {}) do
		for _, label in ipairs(slotNames[slot]) do
			local localized = _G[label]
			if selected[label] or (type(localized) == "string" and selected[localized]) then
				return true
			end
		end
	end
	return false
end

local function UnlearnedMissing(seen, ctx)
	local missing = {}
	-- The client's name filter, not the box: a level search such as "10-20" is an item level range to it.
	local search = C_TradeSkillUI.GetRecipeItemNameFilter()
	local getOnlySkillUps = C_TradeSkillUI.GetOnlyShowSkillUpRecipes
	local onlySkillUps = getOnlySkillUps and ns.Readable(getOnlySkillUps())
 local getMaterials = C_TradeSkillUI.GetOnlyShowMakeableRecipes
 local onlyMaterials = getMaterials and ns.Readable(getMaterials())
	local slots = SelectedSlots()
	local minimum, maximum = 0, 0
	if C_TradeSkillUI.GetRecipeItemLevelFilter then
		local low, high = C_TradeSkillUI.GetRecipeItemLevelFilter()
		minimum, maximum = low or 0, high or 0
	end
	for _, entry in ipairs(ns.UnlearnedRecipes(ctx)) do
		if
			not seen[entry.recipeID]
			and MatchesSearch(entry.name, search)
			and (not onlySkillUps or CanGainSkill(entry, ctx))
   and (not onlyMaterials or HasMaterials(entry.recipeID))
			and MatchesItemLevel(entry.recipeID, minimum, maximum)
			and MatchesSlot(entry.recipeID, slots)
		then
			seen[entry.recipeID] = true
			missing[#missing + 1] = { recipeInfo = UnlearnedInfo(entry) }
		end
	end
	return missing
end

---@param list SkillUpRecipeNodeData[]
---@param key SkillUpSortKey
---@param ctx SkillUpContext?
local function SortRecipes(list, key, ctx)
	local keys, fallback = {}, {}
	for _, data in ipairs(list) do
		keys[data], fallback[data] = key(data.recipeInfo, ctx)
	end
	table.sort(list, function(a, b)
		if keys[a] ~= keys[b] then
			return keys[a] < keys[b]
		end
		local secondA, secondB = fallback[a] or math.huge, fallback[b] or math.huge
		if secondA ~= secondB then
			return secondA < secondB
		end
		local order = strcmputf8i(a.recipeInfo.name, b.recipeInfo.name)
		return order < 0 or (order == 0 and a.recipeInfo.recipeID < b.recipeInfo.recipeID)
	end)
end

-- The flat list: learned recipes in the chosen order, then the unlearned ones under Blizzard's divider, which
-- draws the "Unlearned" label itself.
---@param learned SkillUpRecipeNodeData[]
---@param unlearned SkillUpRecipeNodeData[]
---@return SkillUpTreeProvider
local function Flat(learned, unlearned)
	local sorted = CreateTreeDataProvider()
	for _, data in ipairs(learned) do
		sorted:Insert(data)
	end
	if #unlearned > 0 then
		sorted:Insert({ isDivider = true, dividerHeight = #learned > 0 and 70 or 30 })
		for _, data in ipairs(unlearned) do
			sorted:Insert(data)
		end
	end
	return sorted
end

-- The buff filter's default order: highest required level first, then the name SortRecipes breaks ties on.
---@param recipeInfo TradeSkillRecipeInfo
---@return number
local function BuffLevelKey(recipeInfo)
	return -(ns.BuffLevel(recipeInfo.recipeID) or 0)
end

-- Whether the buff filter narrows the open list. Only a profession with buff recipes is narrowed: one with none
-- keeps its full list (#1118).
---@return boolean
local function BuffFilter()
	if not ns.settings.buffsOnly then
		return false
	end
	local base = C_TradeSkillUI.GetBaseProfessionInfo()
	return base ~= nil
		and ns.BuffProfessionLines()[ns.ProfessionSkillLine(base.professionName, base.professionID)] == true
end

-- Whether this part of the client's tree holds a recipe the list should keep. A favourites entry is a
-- recipe too, so its category stays even when every entry in it is one.
---@param node SkillUpTreeNode
---@return boolean
local function HasRecipe(node)
	for _, child in ipairs(node:GetNodes()) do
		local info = child:GetData().recipeInfo
		if info and info.learned then
			return true
		elseif not info and HasRecipe(child) then
			return true
		end
	end
	return false
end

ns.HasLearnedRecipe = HasRecipe

-- The client's learned categories, copied as they are, with the unlearned recipes after them. A copy
-- loses Blizzard's sort comparator, so the order inserted here is the order drawn. A favourite is
-- copied into its favourites category and into its own category, as the native list draws it.
---@param source SkillUpTreeProvider
---@param extra SkillUpRecipeNodeData[]
---@return SkillUpTreeProvider
local function BuildCategories(source, extra)
	local copied = CreateTreeDataProvider()
	local count = 0
	---@param node SkillUpTreeNode
	---@param target SkillUpTreeProvider|SkillUpTreeNode
	local function Clone(node, target)
		local children, lastLearned = node:GetNodes(), 0
		for index, child in ipairs(children) do
			local info = child:GetData().recipeInfo
			if (info and info.learned) or (not info and HasRecipe(child)) then
				lastLearned = index
			end
		end
		for index, child in ipairs(children) do
			local data = child:GetData()
			if data.recipeInfo and data.recipeInfo.learned then
				count = count + 1
				-- The client's own node data, as in the sorted list: a table of ours would be the addon's and
				-- the selection keeps it for the craft path to read (#350).
				target:Insert(data)
			elseif data.categoryInfo then
				if HasRecipe(child) then
					local category = target:Insert({ categoryInfo = data.categoryInfo })
					if child.IsCollapsed and child:IsCollapsed() and category.SetCollapsed then
						category:SetCollapsed(true)
					end
					Clone(child, category)
				end
			elseif data.isDivider and index < lastLearned then
				target:Insert({ isDivider = true, dividerHeight = data.dividerHeight })
			elseif data.topPadding or data.bottomPadding then
				target:Insert({ topPadding = data.topPadding, bottomPadding = data.bottomPadding })
			end
		end
	end
	Clone(source:GetRootNode(), copied)
	if #extra > 0 then
		copied:Insert({ isDivider = true, dividerHeight = count > 0 and 70 or 30 })
		for _, data in ipairs(extra) do
			copied:Insert(data)
		end
	end
	return copied
end

-- The list SkillUp draws for the client's provider, or nil when the client's own list is already it.
---@param source SkillUpTreeProvider
---@param ctx SkillUpContext?
---@return SkillUpTreeProvider?
function ns.PlanRecipeList(source, ctx)
	pendingLevels = {}
	local buffs = BuffFilter()
	local key = SORT_KEYS[ns.settings.sortMode]
	local unlearnedKey = SORT_KEYS[ns.settings.unlearnedSortMode] or SORT_KEYS.skill
	local learned, unlearned, seen = {}, {}, {}
	local nodeByData, collapsedData = {}, {}
	CollectRecipes(source:GetRootNode(), learned, unlearned, seen, nodeByData, collapsedData, false)
	-- What the client lists unlearned stays, and the bundle's only with the setting on.
	if ns.settings.showUnlearned and ctx then
		for _, data in ipairs(UnlearnedMissing(seen, ctx)) do
			unlearned[#unlearned + 1] = data
		end
	end
	if ns.settings.hideHigherUnlearned and ctx then
		for index = #unlearned, 1, -1 do
			local info = unlearned[index].recipeInfo
			local entry = info.skillUpUnlearned
			local thresholds = ns.RangeThresholds(ctx, info.recipeID, entry and entry.thresholds)
			if thresholds and thresholds[1] and thresholds[1] > ctx.base then
				table.remove(unlearned, index)
			end
		end
		-- Keep the filtered provider even when all unlearned rows were removed.
	end
	if buffs then
		local level = UnitLevel("player") or 0
		for _, list in ipairs({ learned, unlearned }) do
			for index = #list, 1, -1 do
				if not ns.UsableBuff(list[index].recipeInfo.recipeID, level) then
					table.remove(list, index)
				end
			end
		end
		key = key or BuffLevelKey
	end
	if ns.settings.profitableOnly then
		for _, list in ipairs({ learned, unlearned }) do
			for index = #list, 1, -1 do
				local net = ns.NetCost(list[index].recipeInfo.recipeID)
				if not net or net >= 0 then
					table.remove(list, index)
				end
			end
		end
		-- A flat provider is required even with default sorting, including when no recipes qualify.
		key = key or function() return 0 end
	end
	SortRecipes(unlearned, unlearnedKey, ctx)
	if key then
		SortRecipes(learned, key, ctx)
	end
	return {
		mode = key and "flat" or ((#unlearned == 0 and not (ns.settings.hideHigherUnlearned and ctx)) and "native" or "categories"),
		learned = learned, unlearned = unlearned, nodeByData = nodeByData, collapsedData = collapsedData,
	}
end

local function BuildProvider(source, ctx)
	local plan = ns.PlanRecipeList(source, ctx)
	if plan.mode == "native" then return nil end
	if plan.mode == "flat" then return Flat(plan.learned, plan.unlearned) end
	return BuildCategories(source, plan.unlearned)
end

-- What a row is: its recipe (and whether it is the favourites copy), its category, or its spacer. The builders make
-- new tables for categories, dividers and unlearned recipes on every build, so rows compare by this, not by table.
---@param data table
---@return string
local function RowKey(data)
	local info = data.recipeInfo
	if info then
		return "r" .. tostring(info.recipeID) .. (info.favoritesInstance and "f" or "") .. (info.learned and "" or "u")
	end
	if data.categoryInfo then
		return "c" .. tostring(data.categoryInfo.categoryID)
	end
	return ("s%s:%s:%s"):format(tostring(data.dividerHeight), tostring(data.topPadding), tostring(data.bottomPadding))
end

-- Whether two providers hold the same rows in the same order, depth first. A redraw that builds the list already
-- shown keeps the shown provider: replacing it clears the client's row selection, and only the client's own Init
-- selects again. Row text is drawn from the client's live data on each redraw, not from these nodes.
---@param a SkillUpTreeProvider
---@param b SkillUpTreeProvider
---@return boolean
local function SameRows(a, b)
	local left, right = {}, {}
	local function walk(node, out, depth)
		for _, child in ipairs(node:GetNodes()) do
			out[#out + 1] = tostring(depth) .. ":" .. RowKey(child:GetData())
			walk(child, out, depth + 1)
		end
	end
	walk(a:GetRootNode(), left, 0)
	walk(b:GetRootNode(), right, 0)
	if #left ~= #right then
		return false
	end
	for index = 1, #left do
		if left[index] ~= right[index] then
			return false
		end
	end
	return true
end

-- Whether SkillUp may write the client's list now. A linked or guild window lists someone else's recipes. With the
-- gamepad interface on, the client's Create button was refused as tainted after the list was replaced (#313), and
-- replacing the provider refreshes the gamepad footer from addon execution, whose bindings then reach the global
-- binding stack when Professions closes (#967): the gamepad keeps the client's own order.
-- Upstream documents a taint path when the client selects a recipe while walking SkillUp's replacement rows
-- (#1083, #1107). Queue replacement outside the native reassignment callback below so Blizzard can finish its
-- initial selection against its own provider. This reduces the risk; the client still needs to verify the fix.
---@return boolean
local function MayReorder()
	if ns.settings.bankSafeList then return false end
	return not (C_TradeSkillUI.IsTradeSkillLinked() or C_TradeSkillUI.IsTradeSkillGuild() or ns.GamepadUI())
end

ns.MayReorderRecipeList = MayReorder

---@param err unknown
local function ReportBuildFailure(err)
	ns.DebugListChange("recipe list build failed: " .. tostring(err))
	-- Preserve the requested custom sort after a transient failure. The next
	-- invalidation retries the current settings rather than switching to Blizzard order.
	if not warned then
		warned = true
		ns.Print("Recipe list refresh failed; custom sorting settings retained. " .. tostring(err))
	end
end

ns.ReportRecipeListFailure = ReportBuildFailure

---@param scrollBox SkillUpRecipeScrollBox
local function ApplyList(scrollBox)
	if replacing then
		return
	end
	local source = scrollBox:GetDataProvider()
	if not (source and source.GetRootNode) then
		return
	end
	-- A provider the client built replaces the one we kept; ours replacing itself does not.
	if not builtProviders[source] then
		nativeProvider = source
	end
	-- While the list may not be written, nothing is built: the client's own list stays, or, when ours is up (the
	-- gamepad interface came on with the window open), the client's provider goes back once, as 1.15.8 did.
	local ok, built = true, nil
	if MayReorder() then
		-- Rebuild from the client's own provider, so a redraw never sorts or copies our own rows.
		local base = builtProviders[source] and nativeProvider or source
		ok, built = pcall(BuildProvider, base, ns.SkillContext())
	end
	if not ok then
		ReportBuildFailure(built)
		return
	end
	if not built then
		if builtProviders[source] and nativeProvider then
			replacing = true
			local restored, err = pcall(scrollBox.SetDataProvider, scrollBox, nativeProvider, ScrollBoxConstants.RetainScrollPosition)
			replacing = false
			ns.DebugListChange(restored and "native provider restored" or "native provider restore failed")
			if not restored then
				error(err)
			end
		end
		return
	end
	---@cast built SkillUpTreeProvider
	-- If Blizzard's newly assigned provider already has the required rows, keep it too.
	-- Replacing it merely because it is native clears selection and can flicker.
	if SameRows(source, built) then
		return
	end
	builtProviders[built] = true
	replacing = true
	local replaced, err = pcall(scrollBox.SetDataProvider, scrollBox, built, ScrollBoxConstants.RetainScrollPosition)
	replacing = false
	ns.DebugListChange(replaced and "custom provider applied" or "custom provider apply failed")
	if not replaced then
		error(err)
	end
end

-- OnDataProviderReassigned runs inside Blizzard's own SetDataProvider/recipe initialization. Re-entering
-- the scroll box there lets native selection continue against addon-created nodes. Wait until the native
-- stack has unwound instead, and coalesce provider, settings, price and bag-driven invalidations.
-- Use a one-shot OnUpdate on our own frame instead of a zero-delay timer. OnUpdate runs in
-- the UI rendering cycle, so the native intermediate order need not be displayed for a
-- timer interval. It still runs outside the protected native reassignment stack.
-- Always read the latest provider: merchant purchases can produce several native refreshes.
local refreshFrame = CreateFrame("Frame", nil, UIParent)
local refreshQueued = false
local function FlushListRefresh()
	refreshFrame:SetScript("OnUpdate", nil)
	refreshQueued = false
	if not (recipeList and recipeList:IsVisible() and ProfessionsFrame.professionInfo) then
		return
	end
	ns.core.SafeCall("deferred recipe list", function()
		ApplyList(recipeList.ScrollBox)
		Redecorate()
	end)
end
local function QueueListRefresh()
	if replacing or refreshQueued then
		return
	end
	refreshQueued = true
	refreshFrame:SetScript("OnUpdate", FlushListRefresh)
end

-- The list options at the bottom of Blizzard's own Filter menu, each written through its setting so the options
-- panel shows the same values. The same menu serves other recipe lists, so only the crafting page's dropdown gets it.
---@param owner Region
---@param rootDescription RootMenuDescriptionProxy
local function AddFilterMenu(owner, rootDescription)
	-- Blizzard's Filter menu is opened by the client's own gamepad footer, not by this addon. Entries added there are
	-- written by addon code, so the client would build that menu under our taint; the gamepad frame manager then takes
	-- the menu into its focus in the same call and writes its state as ours, and the next secure reader has its
	-- protected SetPreferredGamepadInteractTarget refused and blamed on this addon (#454). With the gamepad interface on
	-- the section adds nothing, and the settings stay in the addon's settings page.
	if not recipeList or owner ~= recipeList.FilterDropdown or ns.GamepadUI() then
		return
	end
	rootDescription:CreateDivider()
	for _, toggle in ipairs({
		{ "showUnlearned", L["List unlearned recipes"] },
		{ "hideHigherUnlearned", L["Hide unlearned recipes above current skill"] },
		{ "buffsOnly", L["Only buffs for your level"] },
		{ "profitableOnly", L["Only profitable recipes"] },
	}) do
		local key = toggle[1]
		rootDescription:CreateCheckbox(toggle[2], function()
			return ns.settings[key] == true
		end, function()
			ns.SetOption(key, not ns.settings[key])
			return MenuResponse.Refresh
		end)
	end
	rootDescription:CreateButton(L["SkillUp Forever settings"], function()
		ns.OpenSettings()
	end)
	rootDescription:CreateTitle(L["Sort recipes"])
	for _, option in ipairs(ns.SORT_OPTIONS) do -- menu-scroll-ok: SORT_OPTIONS is six fixed sort modes
		rootDescription:CreateRadio(option[2], function(mode)
			return ns.settings.sortMode == mode
		end, function(mode)
			ns.SetOption("sortMode", mode)
			return MenuResponse.Refresh
		end, option[1])
	end
	local unlearned = rootDescription:CreateButton(L["Unlearned recipe order"])
	for _, option in ipairs(ns.UNLEARNED_SORT_OPTIONS) do -- menu-scroll-ok: two fixed orders
		unlearned:CreateRadio(option[2], function(mode)
			return ns.settings.unlearnedSortMode == mode
		end, function(mode)
			ns.SetOption("unlearnedSortMode", mode)
			return MenuResponse.Refresh
		end, option[1])
	end
end

-- Adds the options to the client's Filter menu once, before Blizzard_Professions builds it. The section stays
-- registered whatever the input interface: registering it after the client built the menu refreshes that dropdown
-- from SkillUp's call, which writes the dropdown's callback state as ours.
function ns.InitRecipeList()
	Menu.ModifyMenu("MENU_PROFESSIONS_FILTER", AddFilterMenu)
end

function ns.AttachRecipeList()
	local craftingPage = ProfessionsFrame.CraftingPage --[[@as SkillUpCraftingPage]]
	recipeList = craftingPage.RecipeList
	-- Addon-owned shortcut, outside the native recipe list and its protected selection path.
	local settingsButton = CreateFrame("Button", nil, craftingPage)
	settingsButton:SetSize(22, 22)
	settingsButton:SetPoint("TOPRIGHT", craftingPage, "TOPRIGHT", -8, -8)
	settingsButton:SetNormalTexture("Interface\\\\Buttons\\\\UI-OptionsButton")
	settingsButton:SetHighlightTexture("Interface\\\\Buttons\\\\ButtonHilight-Square", "ADD")
	settingsButton:SetScript("OnClick", function() ns.OpenSettings() end)
	settingsButton:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("SkillUp Forever settings")
		GameTooltip:Show()
	end)
	settingsButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
	bindPreview = ns.AttachRecipePreview(craftingPage)
	if ns.settings.sortGameRows then
		if ns.AttachRecipeRows then
			recipeRows = ns.AttachRecipeRows(craftingPage, recipeList)
		else
			ns.Print("Restart WoW after updating to load the new recipe row layout.")
		end
	end
	-- No iterateExisting: it calls back as (frame, data), not (owner, frame, data),
	-- and the list is still empty when Blizzard_Professions finishes loading.
	ScrollUtil.AddInitializedFrameCallback(recipeList.ScrollBox, function(_, row, elementData)
		if recipeRows then
			-- Native initialization may still be assigning the provider or measuring
			-- ScrollBox. Defer decoration together with the custom row layout.
			recipeRows.OnFrameChanged(row)
		else
			DecorateRow(row, elementData)
		end
	end, ns)
	recipeList.ScrollBox:RegisterCallback("OnDataProviderReassigned", function()
		if not replacing then
			ns.DebugListChange("native provider reassigned")
			if recipeRows then recipeRows.OnProviderChanged() else QueueListRefresh() end
		end
	end, ns)
	EventRegistry:RegisterCallback("Professions.RecipeListOnEnter", ns.ShowRecipeTooltip, ns)
	ns.WhenEvent("ITEM_DATA_LOAD_RESULT", function(itemID, success)
		local slotPending = pendingSlots[itemID]
		pendingSlots[itemID] = nil
		local levelPending = pendingLevels[itemID]
		pendingLevels[itemID] = nil
		local appearancePending = appearanceRequests[itemID] == "pending"
		if appearancePending then appearanceRequests[itemID] = "done" end
		if levelPending or (appearancePending and success) or (slotPending and success and OutputEquipLocation(itemID) ~= nil) then
			return "recipeFilter"
		end
	end)
	ns.WhenEvent("INPUT_DEVICE_INTERFACE_TRANSITION" --[[@as WowEvent]], function()
		if recipeList:IsVisible() then
			if recipeRows then recipeRows.Invalidate(true) else QueueListRefresh() end
		end
	end)
	ns.WhenStale("recipeList", function()
		if recipeRows then recipeRows.Invalidate(true) else QueueListRefresh() end
	end)
	ns.AttachRoute()
	ns.AttachGear()
	if ns.AttachBuffs then
		ns.AttachBuffs()
	end
	ns.AttachAuctionSearch()
	ns.AttachDetailsBar()
end

end local _, ForeverCoreHostNs = ... if type(ForeverCoreHostNs) == "table" and type(ForeverCoreHostNs.ForeverCoreHostChunks) == "table" then local chunks = ForeverCoreHostNs.ForeverCoreHostChunks chunks[#chunks + 1] = ForeverCoreHostChunk else return ForeverCoreHostChunk(...) end
