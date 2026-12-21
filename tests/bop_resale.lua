-- Run from repository root: lua tests/bop_resale.lua
local knows, calls, requests = false, 0, {}
local bindings = { [1] = 1, [2] = 2, [3] = 0, [4] = nil }
Enum = { SpellBookSpellBank = { Player = 0 }, ItemBind = { OnAcquire = 1 } }
C_SpellBook = { IsSpellKnown = function(id, bank)
	assert(id == 13262 and bank == 0)
	return knows
end }
C_Item = { GetItemInfo = function(id)
	if bindings[id] == nil and id ~= 5 then return nil end
	return "Test item", nil, 2, 30, 20, nil, nil, 1, nil, nil, 100, 4, 1, bindings[id]
end }
Auctionator = { API = { v1 = {
	GetAuctionPriceByItemID = function(_, id) return id == 10940 and 1000 or 5000 end,
	GetAuctionAgeByItemID = function() return 0 end,
} } }
TSM_API = { GetCustomPriceValue = function() return 5000 end }
DisenchantBuddy = {
	API = { v1 = { GetDisenchantResults = function()
		calls = calls + 1
		return { { itemId = 10940, probability = 100, minQuantity = 1, maxQuantity = 1 } }
	end } },
	GetMaterialPrice = function() return 1000 end,
}
local events, changed = {}, 0
C_Timer = { After = function(_, work) work() end }
local ns = {
	settings = { priceSource = "auctionator", craftValue = "highest" }, db = {},
	Readable = function(v) return v end,
	RequestItemData = function(id) requests[id] = (requests[id] or 0) + 1 end,
	WhenStale = function() end,
	WhenEvent = function(event, work)
		events[event] = events[event] or {}
		events[event][#events[event] + 1] = work
	end,
	Changed = function(kind) assert(kind == "prices"); changed = changed + 1 end,
}
assert(loadfile("Integrations/Prices.lua"))("SkillUpForever", ns)
ns.RecipeOutput = function(id) return { itemID = id, quantity = 2 } end
ns.InitPrices()
local bop = ns.CraftSaleValues(1)
assert(bop.vendor.copper == 200 and not bop.auction and not bop.disenchant and not bop.salvager)
assert(bop.disenchantReason:find("requires Disenchant", 1, true))
assert(ns.BestCraftSale(bop, "highest_salvager").source == "vendor")
assert(not ns.BestCraftSale(bop, "disenchant"))
assert(not ns.CraftSaleValues(1, "sale").sale)
assert(not ns.DisenchantBuddySalvagerValue(1) and calls == 0)
for _, id in ipairs({ 2, 3 }) do
	local tradable = ns.CraftSaleValues(id)
	assert(tradable.auction.copper == 9500)
	assert(tradable.disenchant.copper == 1900 and tradable.salvager.copper == 2850)
	assert(ns.DisenchantBuddySalvagerValue(id) == 1500)
end
knows = true
assert(events.SPELLS_CHANGED[1]() == "prices")
assert(events.SPELLS_CHANGED[1]() == nil)
bop = ns.CraftSaleValues(1)
assert(not bop.auction and bop.disenchant.copper == 1900 and bop.salvager.copper == 2850)
assert(ns.BestCraftSale(bop, "highest_salvager").source == "salvager")
assert(ns.DisenchantBuddySalvagerValue(1) == 1500)
knows = false
assert(events.SPELLS_CHANGED[1]() == "prices")
local pending = ns.CraftSaleValues(4)
assert(not pending.auction and not pending.disenchant and pending.disenchantReason:find("binding data"))
assert(requests[4] == 1, "sell and binding should share a single request")
bindings[4] = 2
events.GET_ITEM_INFO_RECEIVED[1](4, true)
assert(changed == 1)
assert(ns.CraftSaleValues(4).disenchant.copper == 1900)
-- A success notification without actual binding data should not start
-- another list refresh; an unrelated future refresh can retry the request.
local unresolved = ns.CraftSaleValues(5)
assert(unresolved.vendor.copper == 200 and not unresolved.auction and not unresolved.disenchant)
assert(requests[5] == 1)
events.GET_ITEM_INFO_RECEIVED[1](5, true)
assert(changed == 1, "unresolved binding must not trigger endless repricing")
ns.CraftSaleValues(5)
assert(requests[5] == 2)
events.GET_ITEM_INFO_RECEIVED[1](5, false)
assert(changed == 1)
ns.CraftSaleValues(5)
assert(requests[5] == 3)
bindings[5] = 2
events.GET_ITEM_INFO_RECEIVED[1](5, true)
assert(changed == 2 and ns.CraftSaleValues(5).disenchant.copper == 1900)
print("Bind on Pickup valuation and item-data refresh tests passed")
