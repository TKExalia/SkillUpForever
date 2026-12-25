-- Run from repository root: lua tests/character_settings.lua
-- Stub the game APIs needed to execute Core's real initialization callback.
local function noop() end
C_AddOns = { GetAddOnMetadata = function() return "test" end }
ForeverCore = { Register = function() return { Attach = noop, SafeCall = noop } end }
CreateColor = function() return {} end
Enum = { TradeskillRelativeDifficulty = { Optimal = 1, Medium = 2, Easy = 3, Trivial = 4 } }
CreateFrame = function() return { RegisterEvent = noop, SetScript = noop } end
SlashCmdList = {}
EventUtil = { ContinueOnAddOnLoaded = noop }
GetBuildInfo = function() return "", "test" end

local function login(account, character)
	SkillUpForeverDB, SkillUpForeverCharacterDB = account, character
	local start
	local ns = {
		L = setmetatable({}, { __index = function(_, key) return key end }),
		AfterEvents = noop,
		OnFilesLoaded = function(fn) start = fn end,
		RecipeData = {}, ItemGear = {}, ProfessionSkillLines = {},
		TrainerFees = {}, TrainerRanks = {}, Catalogue = {},
		PlanRoute = noop, CraftedGear = noop, Changed = noop, ReportLines = noop, Stats = {},
		RegisterSettings = noop, InitCatalogue = noop, WhenEvent = noop, InitLive = noop,
		InitPrices = noop, AttachItemTooltips = noop, InitShopping = noop, InitRecipeList = noop,
	}
	assert(loadfile("Core/Core.lua"))("SkillUpForever", ns)
	ns.NoteBuild = noop
	start()
	return ns
end

local account = {
	deV4Migrated = true, gatheredValueSeen = true, reagentTooltipOffSeen = true,
	workingOvertimeOffSeen = true, includeWorkingOvertime = true,
	showRowChance = false, showRowPrices = false, craftValue = "vendor",
	sortMode = "profit", routeTargets = { [171] = 225 }, trackedProfessions = { [171] = false },
	vendor = { [1] = 45 }, learned = { Mage = { [123] = true } },
}
local mage = login(account)
local mageSaved = SkillUpForeverCharacterDB
assert(mage.settings == mageSaved and mage.db == account)
assert(mage.settings.includeWorkingOvertime == true and mage.settings.showRowChance == false)
assert(mage.settings.showRowPrices == false and mage.settings.craftValue == "vendor")
assert(mage.settings.sortMode == "profit" and mage.settings.routeTargets[171] == 225)
assert(mage.settings.trackedProfessions[171] == false)
assert(mage.settings.routeTargets ~= account.routeTargets)
assert(mage.settings.trackedProfessions ~= account.trackedProfessions)
assert(mage.settings.vendor == nil and mage.settings.learned == nil)
assert(mage.settings.showRowItemQuality == false and mage.settings.showRowItemIcon == false)
mage.settings.showRowItemQuality = true
mage.settings.showRowItemIcon = true
mage.settings.sortMode = "cost"
mage.settings.showRowChance = true
mage.settings.routeTargets[171] = 300
mage.settings.trackedProfessions[171] = true
mage.db.vendor[1] = 50

local paladin = login(account)
assert(paladin.settings.sortMode == "profit" and paladin.settings.showRowChance == false)
assert(paladin.settings.routeTargets[171] == 225 and paladin.settings.trackedProfessions[171] == false)
assert(paladin.db.vendor[1] == 50 and paladin.db.learned.Mage[123] == true)
assert(paladin.settings.showRowItemQuality == false and paladin.settings.showRowItemIcon == false)
paladin.settings.craftValue = "auction"

mageSaved.windowScale = 999
mageSaved.priceSource = "invalid"
local returned = login(account, mageSaved)
assert(returned.settings.sortMode == "cost" and returned.settings.showRowChance == true)
assert(returned.settings.craftValue == "vendor" and returned.settings.routeTargets[171] == 300)
assert(returned.settings.trackedProfessions[171] == true)
assert(returned.settings.showRowItemQuality == true and returned.settings.showRowItemIcon == true)
assert(returned.settings.windowScale == 100 and returned.settings.priceSource == "auctionator")
assert(account.sortMode == "profit" and account.routeTargets[171] == 225)
local fresh = login(nil)
assert(fresh.settings.sortMode == "blizzard" and fresh.settings.showRowChance == true)
assert(fresh.settings.craftValue == "highest" and next(fresh.settings.routeTargets) == nil)
print("Character settings migration and isolation passed")

-- Every resale source has a unique one-character display suffix.
fresh.Model = { RoundMoney = function(amount) return amount end }
fresh.FormatSigned = function(amount) return tostring(amount) end
for source, marker in pairs({ vendor = "V", auction = "A", disenchant = "D", salvager = "S", sale = "R" }) do
	assert(fresh.FormatRowProfit({ value = { source = source } }, 42) == "42 |cffaaaaaa" .. marker .. "|r")
end
print("Single-character resale markers passed")
