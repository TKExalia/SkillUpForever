-- Run from repository root: lua tests/recipe_row_appearance.lua
-- Mock the real native row decorator and shared supplemental row appearance.
unpack = unpack or table.unpack
local function noop() end
local function rgb(r,g,b) return {r,g,b} end
local function color(r,g,b) return {r=r,g=g,b=b,GetRGB=function() return r,g,b end} end
GRAY_FONT_COLOR = color(.5,.5,.5)
HIGHLIGHT_FONT_COLOR = color(1,1,1)
ITEM_QUALITY_COLORS = {[0]=color(.6,.6,.6),[1]=HIGHLIGHT_FONT_COLOR,[2]=color(0,1,0),[3]=color(0,.5,1)}
local normal = color(.9,.9,.9)
local function region()
	local f = {shown=true,text="",width=100,point={}}
	function f:SetPoint(...) self.point={...} end
	function f:GetPoint() return unpack(self.point) end
	function f:ClearAllPoints() self.point={} end
	function f:SetSize(w,h) self.width,self.height=w,h end
	function f:SetWidth(w) self.width=w end
	function f:GetWidth() return self.width end
	function f:GetLeft() return self.point[4] end
	function f:SetText(s) self.text=s end
	function f:SetFormattedText(fmt,...) self.text=fmt:format(...) end
	function f:GetUnboundedStringWidth() return #self.text*5 end
	f.GetStringWidth=f.GetUnboundedStringWidth
	function f:SetTextColor(...) self.color=rgb(...) end
	function f:SetTexture(id) self.texture=id end
	function f:Hide() self.shown=false end
	function f:Show() self.shown=true end
	function f:IsShown() return self.shown end
	f.SetJustifyH=noop
	return f
end
local function makeRow(unlearned)
	local row={Label=region(),Count=region(),LockedIcon=region(),hover=false}
	row.Label:SetPoint("LEFT",row,"LEFT",21,0)
	row.Label:SetText("A Very Long Crafted Item Recipe Name With Plenty Of Letters")
	row.Label:SetTextColor((unlearned and GRAY_FONT_COLOR or normal):GetRGB())
	row.LockedIcon:Hide()
	function row:GetRight() return 260 end
	function row:CreateTexture() self.icon=region(); return self.icon end
	function row:CreateFontString() self.summary=region(); return self.summary end
	function row:IsMouseOver() return self.hover end
	function row:GetLabelColor() return unlearned and GRAY_FONT_COLOR or normal end
	function row:HookScript(script,fn) self[script]=fn end
	row.EnableMouse=noop; row.SetMouseMotionEnabled=noop
	return row
end
local icons={[101]=1001,[102]=1002}
local qualities={[101]=3,[102]=1}
local iconReads, qualityReads, outputReads, requests, events=0,0,0,{},{}
C_Item={
	GetItemIconByID=function(id) iconReads=iconReads+1; return icons[id] end,
	GetItemQualityByID=function(id) qualityReads=qualityReads+1; return qualities[id] end,
}
C_TradeSkillUI={GetCraftableCount=function() return 2 end}
Professions={GetHighestLearnedRecipe=function(info) return info end}
ProfessionsFrame={CraftingPage={RecipeList={ScrollBox={RegisterCallback=noop}}}}
CreateFrame=function() return {SetSize=noop,SetPoint=noop,SetNormalTexture=noop,SetHighlightTexture=noop,SetScript=noop} end
ScrollUtil={AddInitializedFrameCallback=noop}
EventRegistry={RegisterCallback=noop}
local ns={
	L=setmetatable({},{__index=function(_,k) return k end}),
	settings={showRowText=true,showRowPrices=true,showRowChance=true},
	Readable=function(v) if v~="secret" then return v end end,
	RecipeOutput=function(id) outputReads=outputReads+1; if id~=4 then return {itemID=100+id} end end,
	RequestItemData=function(id) requests[id]=(requests[id] or 0)+1 end,
	AttachRecipePreview=function() return noop end,
	AttachGear=noop,AttachRoute=noop,AttachAuctionSearch=noop,AttachDetailsBar=noop,
	WhenEvent=function(event,fn) events[event]=fn end,WhenStale=noop,
	HideOwnedTooltip=noop,SkillContext=function() return {} end,
	Describe=function() return {chance=1,net=-5} end,
	FormatRowProfit=function() return "-5 V" end,FormatRow=function() return "100%" end,
	RowColor=function() return normal end,LearnSourceText=function() return "Trainer 100" end,
}
assert(loadfile("UI/RecipeList.lua"))("SkillUpForever",ns)
ns.AttachRecipeList()
local function node(id, learned)
	return {GetData=function() return {recipeInfo={recipeID=id,learned=learned}} end}
end
local row=makeRow(false)
local function decorate(id) ns.DecorateRecipeRow(row,node(id,true)) end
local function labelOffset(r) return r.Label.point[4] end
local function tint(r,g,b,c) return r.Label.color[1]==g and r.Label.color[2]==b and r.Label.color[3]==c end
decorate(1)
assert(outputReads==0 and iconReads==0 and qualityReads==0 and not row.icon)
local nameWidth=row.Label:GetWidth()
local summary=row.summary.text
assert(row.summary.shown and summary:find("100%%") and summary:find("V"))
ns.settings.showRowItemQuality=true
decorate(1)
assert(tint(row,0,.5,1) and not row.icon and iconReads==0 and row.Label:GetWidth()==nameWidth)
-- Native hover temporarily highlights the row; leaving restores the rarity, not the count.
row.hover=true; row.Label:SetTextColor(1,1,1)
decorate(1)
assert(tint(row,1,1,1))
row.hover=false; row.OnLeave(row)
assert(tint(row,0,.5,1))
ns.settings.showRowItemIcon=true
decorate(1)
assert(row.icon.shown and row.icon.texture==1001 and row.icon.width==14)
assert(labelOffset(row)==39 and row.Label:GetWidth()==nameWidth-18)
assert(row.summary.shown and row.summary.text==summary and row.Count.shown)
ns.settings.showRowItemQuality=false
decorate(1)
assert(tint(row,.9,.9,.9) and row.icon.shown and labelOffset(row)==39)
ns.settings.showRowItemQuality=true
decorate(2)
assert(row.icon.texture==1002 and tint(row,.9,.9,.9) and labelOffset(row)==39)
-- Unknown data on a recycled row clears old appearance, requests once and refreshes on arrival.
qualities[103]="secret"
decorate(3); decorate(3)
assert(not row.icon.shown and labelOffset(row)==21 and tint(row,.9,.9,.9) and requests[103]==1)
icons[103]=1003; qualities[103]=2
assert(events.ITEM_DATA_LOAD_RESULT(103,true)=="recipeFilter")
assert(events.ITEM_DATA_LOAD_RESULT(103,true)==nil)
decorate(3)
assert(row.icon.shown and row.icon.texture==1003 and tint(row,0,1,0))
-- No item output: never substitute the pattern or spell icon.
decorate(4)
assert(not row.icon.shown and labelOffset(row)==21 and tint(row,.9,.9,.9) and requests[104]==nil)
-- The options are independent of summary text.
ns.settings.showRowText=false
decorate(1)
assert(row.icon.shown and tint(row,0,.5,1) and not row.summary.shown)
ns.settings.showRowItemIcon=false
decorate(1)
assert(labelOffset(row)==21 and not row.icon.shown and tint(row,0,.5,1))
-- The addon-owned unlearned row uses the same appearance path and returns its width reservation.
ns.settings.showRowItemIcon=true
local extra=makeRow(true)
local space=ns.ApplyRecipeRowAppearance(extra,1,false)
assert(space==18 and extra.icon.texture==1001 and tint(extra,0,.5,1))
space=ns.ApplyRecipeRowAppearance(extra,2,false)
assert(space==18 and extra.icon.texture==1002 and tint(extra,.5,.5,.5))
ns.settings.showRowItemQuality=false; ns.settings.showRowItemIcon=false
space=ns.ApplyRecipeRowAppearance(extra,1,false)
assert(space==0 and labelOffset(extra)==21 and not extra.icon.shown and tint(extra,.5,.5,.5))
print("Optional recipe row icon, rarity, fit, hover and delayed item data regression tests passed")
