-- Run from the repository root: lua tests/salvager_values.lua
local ns = { settings = { priceSource = "auctionator", craftValue = "highest" }, Readable = function(v) return v end }
local prices = { [10940] = 100, [10938] = 300, [10978] = 1000, [20725] = 2000, [11083] = 1, [90001] = 200, [90002] = 500, [90003] = 150 }
Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(_, id) return prices[id] end } } }
C_Item = { GetItemInfo = function(id) return "Item " .. id, nil, 2, 20, nil, nil, nil, nil, nil, nil, 125, 4, 1, 2 end }
local function result(id, probability, min, max)
    return { itemId = id, probability = probability, minQuantity = min, maxQuantity = max }
end
local outcomes = {
    [90001] = { result(10940, 75, 2, 3), result(10938, 20, 1, 2), result(10978, 5, 1, 1) },
    [90002] = { result(10978, 100, 1, 1) },
    [90003] = { result(16204, 100, 1, 2) },
    [90005] = { result(20725, 100, 1, 1) },
    [90006] = { result(11083, 100, 1, 1) },
}
DisenchantBuddy = {
    API = { v1 = { GetDisenchantResults = function(_, id) return outcomes[id] end } },
    GetMaterialPrice = function(id) return prices[id] end,
    IsModifierDown = function(mod) return mod ~= "SHIFT" end,
}
DisenchantBuddy_Profile = {}
assert(loadfile("Integrations/Prices.lua"))("SkillUpForever", ns)
ns.RecipeOutput = function(id) return { itemID = id == 90004 and 90001 or id, quantity = id == 90004 and 2 or 1 } end
local values = ns.CraftSaleValues(90001)
assert(values.disenchant.copper == 311 and values.disenchant.source == "disenchant")
assert(values.salvager.copper == 375 and values.salvager.source == "salvager")
assert(ns.BestCraftSale(values, "highest").source == "disenchant")
assert(ns.BestCraftSale(values, "noauction").source == "disenchant")
assert(ns.BestCraftSale(values, "salvager").source == "salvager")
assert(ns.BestCraftSale(values, "highest_salvager").source == "salvager")
assert(ns.BestCraftSale(values, "noauction_salvager").source == "salvager")
for _, mode in ipairs({"highest", "noauction", "disenchant", "salvager", "highest_salvager", "noauction_salvager"}) do
    assert(ns.BestCraftSale(ns.CraftSaleValues(90001, mode), mode).copper == (mode:find("salvager") and 375 or 311))
end
assert(ns.CraftSaleValues(90004).disenchant.copper == 622)
assert(ns.CraftSaleValues(90004).salvager.copper == 751)
assert(ns.DisenchantBuddySalvagerValue(90001) == 395)
local shards = ns.CraftSaleValues(90002)
assert(shards.disenchant.copper == 950 and shards.salvager.copper == 950)
assert(ns.DisenchantBuddySalvagerValue(90002) == nil)
for _, id in ipairs({90002, 90005}) do
    for _, mode in ipairs({"salvager", "highest_salvager", "noauction_salvager"}) do
        local equal = ns.CraftSaleValues(id, mode)
        assert(equal.disenchant.copper == equal.salvager.copper)
        assert(ns.BestCraftSale(equal, mode).source == "disenchant")
    end
end
local roundedTie = ns.CraftSaleValues(90006, "salvager")
assert(roundedTie.disenchant.copper == 1 and roundedTie.salvager.copper == 1)
assert(ns.BestCraftSale(roundedTie, "salvager").source == "disenchant")
local missing = ns.CraftSaleValues(90003)
assert(missing.disenchant == nil and missing.salvager == nil and missing.disenchantReason and missing.salvagerReason)
assert(ns.DisenchantBuddySalvagerValue(90003) == nil)
assert(ns.DisenchantBuddySalvagerValue(99999) == nil)
DisenchantBuddy_Profile.ShowAveragePrice = false
assert(ns.DisenchantBuddySalvagerValue(90001) == nil)
DisenchantBuddy_Profile.ShowAveragePrice = true
DisenchantBuddy_Profile.Modifier = "SHIFT"
assert(ns.DisenchantBuddySalvagerValue(90001) == nil)
DisenchantBuddy_Profile.Modifier = "OFF"
DisenchantBuddy_Profile.HideWithoutEnchanting = true
assert(ns.DisenchantBuddySalvagerValue(90001) == nil)
Enum = { SpellBookSpellBank = { Player = 0 } }
C_SpellBook = { IsSpellKnown = function(id) return id == 13262 end }
assert(ns.DisenchantBuddySalvagerValue(90001) == 395)
-- The existing tooltip post-call adds exactly one companion line and does not
-- modify Buddy's own normal estimate or require any recipe resale setting.
ns.settings.reagentTooltip = "off"
ns.settings.craftValue = "none"
ns.TrackedNeeds = function() return {} end
ns.Usable = function() return true end
ns.WhenStale = function() end
ns.WhenEvent = function() end
ns.L = setmetatable({}, { __index = function(_, key) return key end })
C_CurrencyInfo = { GetCoinTextureString = tostring }
Enum.TooltipDataType = { Item = 1, Object = 2, Unit = 3 }
local callbacks = {}
TooltipDataProcessor = { AddTooltipPostCall = function(kind, cb) callbacks[kind] = cb end }
assert(loadfile("UI/Tooltip.lua"))("SkillUpForever", ns)
ns.AttachItemTooltips()
local tooltip = { lines = { {"Normal Buddy average", "328"} } }
function tooltip:AddDoubleLine(left, right) self.lines[#self.lines + 1] = { left, right } end
function tooltip:HookScript(_, cb) self.cleared = cb end
local function hover() callbacks[1](tooltip, {id = 90001}) end
hover()
hover()
assert(#tooltip.lines == 2 and tooltip.lines[1][2] == "328")
assert(tooltip.lines[2][1] == "Expected DE with Salvager" and tooltip.lines[2][2] == "395")
DisenchantBuddy_Profile.Modifier = "SHIFT"
hover()
DisenchantBuddy_Profile.Modifier = "OFF"
hover()
assert(#tooltip.lines == 2)
tooltip:cleared()
tooltip.lines = {}
hover()
assert(#tooltip.lines == 1)
DisenchantBuddy = nil
assert(ns.DisenchantBuddySalvagerValue(90001) == nil)
assert(ns.CraftSaleValues(90001).salvager == nil)
print("salvager valuation regression tests passed")
