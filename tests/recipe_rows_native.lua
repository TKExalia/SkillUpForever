-- Minimal frame simulation: native row layout must sort by moving native frames, never replacing provider.
local function noop() end
unpack = unpack or table.unpack
local pending = {}
local function tick()
	local now = {}
	for frame, fn in pairs(pending) do now[frame] = fn end
	for frame, fn in pairs(now) do fn(frame) end
end
local function frame()
	local f = { points = {}, shown = true, alpha = 1, text = "", width = 320, height = 300, mouse = true }
	function f:SetPoint(...) self.points[#self.points + 1] = {...} end
	function f:GetPoint(i) return unpack(self.points[i] or {}) end
	function f:GetNumPoints() return #self.points end
	function f:ClearAllPoints() self.points = {} end
	function f:GetWidth() return self.width end
	function f:GetHeight() return self.height end
	function f:SetWidth(w) self.width = w end
	function f:SetHeight(h) self.height = h end
	function f:GetFrameLevel() return 1 end
	function f:DoesClipChildren() return false end
	function f:GetHitRectInsets() return 0, 0, 0, 0 end
	function f:IsMouseClickEnabled() return self.mouse end
	function f:IsMouseMotionEnabled() return self.mouse end
	function f:SetMouseClickEnabled(v) self.mouse = v end
	function f:SetMouseMotionEnabled(v) self.mouse = v end
	function f:SetScript(name, fn) if name == "OnUpdate" then pending[self] = fn end end
	function f:Show() self.shown = true end
	function f:Hide() self.shown = false end
	function f:IsShown() return self.shown end
	function f:IsVisible() return self.shown end
	function f:SetShown(v) self.shown = v end
	function f:SetAlpha(a) self.alpha = a end
	function f:SetText(s) self.text = s end
	function f:GetUnboundedStringWidth() return #self.text * 5 end
	function f:CreateTexture() return frame() end
	function f:CreateFontString() return frame() end
	return setmetatable(f, { __index = function(_, key)
		if key == "Back" or key == "Forward" or key == "Track" or key == "NoResultsText" or key == "SkillUps" or key == "LockedIcon" or key == "CollapseButton" then return nil end
		return noop
	end })
end
CreateFrame = function() return frame() end
GRAY_FONT_COLOR = { GetRGB = function() return .5, .5, .5 end }
C_TradeSkillUI = { GetBaseProfessionInfo = function() return { professionID = 171 } end,
	GetRecipeItemNameFilter = function() return "" end }
EventRegistry = { RegisterCallback = noop }
ScrollUtil = { AddReleasedFrameCallback = noop }
local recipeList, box = frame(), frame()
recipeList.ScrollBox, recipeList.ScrollBar = box, frame()
local target = frame()
local row1, row2 = frame(), frame()
row1:SetPoint("TOPLEFT", target, "TOPLEFT", 0, 0)
row2:SetPoint("TOPLEFT", target, "TOPLEFT", 0, -21)
local d1, d2 = {recipeInfo={recipeID=1}}, {recipeInfo={recipeID=2}}
local n1, n2 = { GetData=function() return d1 end }, { GetData=function() return d2 end }
local source = { GetRootNode = function() return {} end }
function box:GetDataProvider() return source end
function box:GetDataProviderSize() return 2 end
function box:GetDerivedExtent() return 50 end
function box:GetScrollTarget() return target end
function box:ForEachFrame(fn) fn(row1, n1); fn(row2, n2) end
function box:SetDataProvider() error("native provider must never be replaced") end
local extra = {recipeInfo={recipeID=3, name="Unlearned", skillUpUnlearned={}}}
local ns = {
	settings={sortMode="cost",unlearnedSortMode="cost",showRowText=true,showRowPrices=true},
	MayReorderRecipeList=function() return true end,
	PlanRecipeList=function()
		return {mode="flat", learned={d2,d1}, unlearned={extra}, nodeByData={[d1]=n1,[d2]=n2},collapsedData={}}
	end,
	SkillContext=function() return {} end, WhenStale=noop, DecorateRecipeRow=noop,
	SetRecipeRowInView=noop, HideOwnedTooltip=noop, DebugListChange=noop,
	PreviewRecipeID=noop, LearnSourceText=function() return "Trainer" end,
	Describe=function() return {net=-10,perSkillUp=-20,chance=1} end,
	FormatRowProfit=function() return "+20" end, FormatRow=function() return "100%" end,
}
assert(loadfile("UI/RecipeRows.lua"))("SkillUpForever",ns)
local controller=ns.AttachRecipeRows({}, recipeList)
controller.OnProviderChanged()
tick()
tick()
local _, anchor1, _, _, y1=row1:GetPoint(1)
local _, anchor2, _, _, y2=row2:GetPoint(1)
assert(anchor1==box and anchor2==box and y1==-21 and y2==0, "native rows should move into sorted order")
assert(box:GetDataProvider()==source)
controller.Invalidate(true)
tick()
assert(box:GetDataProvider()==source)
ns.MayReorderRecipeList=function() return false end
controller.Invalidate()
tick()
assert(select(2,row1:GetPoint(1))==target and select(2,row2:GetPoint(1))==target, "native anchors restored")
print("Native row layout simulation passed")
