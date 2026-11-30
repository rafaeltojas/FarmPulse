-- Run with Lua 5.1 from the FarmPulse directory.
local farm, frames, now = {}, {}, 0
local function noop() end
local methods = {}
local function widget(name)
    local w = setmetatable({shown=true, enabled=true, scripts={}, events={}, scroll=0}, {__index=methods})
    if name then _G[name] = w end
    return w
end
for _, method in ipairs({"SetFrameStrata","SetClampRectInsets","SetAllPoints","StopMovingOrSizing",
    "SetMovable","SetClampedToScreen","SetColorTexture","SetTextColor","SetTexture","SetTexCoord","SetHighlightTexture",
    "SetAtlas","SetBlendMode","SetJustifyH","SetWordWrap","SetScrollChild","UpdateScrollChildRect",
    "RegisterForDrag","EnableMouse","SetID","SetShadowColor","SetShadowOffset","SetDisabledFontObject",
    "SetTitle","SetPortraitToAsset","SetHyperlink","SetOwner","AddLine","AddDoubleLine","SetNormalFontObject","SetHighlightFontObject"}) do
    methods[method] = noop
end
function methods:SetScale(value) self.scale=value end
function methods:GetScale() return self.scale or 1 end
function methods:GetEffectiveScale() return self:GetScale() * (self.parent and self.parent:GetEffectiveScale() or 1) end
function methods:SetPoint(...) self.anchor={...} end
function methods:ClearAllPoints() self.anchor,self.dragCenter=nil,nil end
function methods:GetCenter()
    if self.dragCenter then return unpack(self.dragCenter) end
    if self.anchor and self.anchor[1]=="CENTER" and self.anchor[2]==UIParent then
        local x,y=UIParent:GetCenter()
        return x/self:GetScale()+self.anchor[4],y/self:GetScale()+self.anchor[5]
    end
    return self:GetWidth()/2,self:GetHeight()/2
end
function methods:SetMinMaxValues(lo,hi) self.min,self.max=lo,hi end
function methods:SetValueStep(step) self.step=step end
function methods:GetValue() return self.value end
function methods:SetValue(value)
    if self.value==value then return end
    self.value=value
    if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self,value) end
end
function methods:GetWidth() return self.width or 14 end
function methods:GetHeight() return self.height or 14 end
function methods:GetStringWidth() return 35 end
function methods:SetWidth(v) self.width = v end
function methods:SetHeight(v) self.height = v end
function methods:SetSize(w,h) self.width,self.height=w,h end
function methods:SetText(v) self.text=v end
function methods:SetScript(k,v) self.scripts[k]=v end
function methods:HookScript(k,v) self.scripts[k]=v end
function methods:RegisterEvent(k) self.events[k]=true end
function methods:UnregisterEvent(k) self.events[k]=nil end
function methods:CreateFontString() return widget() end
function methods:CreateTexture() return widget() end
function methods:SetBackdrop(style) self.backdrop=style end
function methods:SetBackdropColor(...) self.backdropColor={...} end
function methods:SetBackdropBorderColor(...) self.borderColor={...} end
function methods:IsShown() return self.shown end
function methods:SetShown(v)
    if self.shown == v then return end
    self.shown=v
    local fn=self.scripts[v and "OnShow" or "OnHide"]
    if fn then fn(self) end
end
function methods:Show() self:SetShown(true) end
function methods:Hide() self:SetShown(false) end
function methods:Enable() self.enabled=true end
function methods:Disable() self.enabled=false end
function methods:SetEnabled(v) self.enabled=v end
function methods:LockHighlight() self.locked=true end
function methods:UnlockHighlight() self.locked=false end
function methods:SetAlpha(v) self.alpha=v end
function methods:SetVerticalScroll(v) self.scroll=v end
function methods:GetVerticalScroll() return self.scroll end
function methods:IsOwned() return false end
function methods:Click() assert(self.shown and self.enabled); self.scripts.OnClick(self) end
function CreateFrame(_,name,parent,template)
    local w=widget(name)
    w.parent,w.template=parent,template
    if template=="PortraitFrameTemplate" then w.TitleContainer,w.CloseButton=widget(),widget() end
    if template=="ColumnDisplayButtonShortTemplate" then w.Text=widget() end
    frames[#frames+1]=w
    return w
end
local function emit(event, ...)
    for _,w in ipairs(frames) do if w.events[event] then w.scripts.OnEvent(w,event,...) end end
end
function GetTime() return now end
function GetRealZoneText() return "Azshara" end
function GetSubZoneText() return "Legash Encampment" end
time=function() return 1000+now end
date=os.date
UIParent,GameTooltip=widget(),widget()
UIParent:SetSize(1920,1080)
UIParent:SetScale(0.8)
local callbacks={}
EventRegistry={RegisterCallback=function(_,event,fn,owner)
    callbacks[event]=function() fn(owner) end
end}
StaticPopupDialogs,SlashCmdList,ITEM_QUALITY_COLORS={},{},{}
C_Timer={After=function(_,fn) fn() end,NewTicker=noop}
LOOT_ITEM_SELF_MULTIPLE="You receive loot: %sx%d."
LOOT_ITEM_SELF="You receive loot: %s."
LOOT_ITEM_PUSHED_SELF="You receive item: %s."
YOU_LOOT_MONEY="You loot %s"
SILVER_AMOUNT="%d Silver"
C_Item={GetItemInfo=function(link) return "Ore",link,1,50,1,"","",20,"",42,250,0,0,0 end}
Auctionator={API={v1={GetAuctionPriceByItemID=function() return 400 end}}}
FarmPulseDB={expanded=true, x=42, y=30}
for _,m in ipairs({"Session","Minimap","Panel"}) do assert(loadfile(m..".lua"))("FarmPulse",farm) end
emit("PLAYER_LOGIN")
local p=FarmPulsePanel
assert(p.standard.template=="PortraitFrameTemplate" and p.standard.shown and not p.mini.shown and p.run.template=="UIPanelButtonTemplate")
assert(p.details.template=="InsetFrameTemplate" and p.details.shown and FarmPulseDB.view=="items")
local function checkNavigation(selected, detail)
    local bar=p.tabs[1].parent
    local top=-bar.anchor[3]
    assert(bar.parent==p.standard and bar.anchor[1]=="TOPLEFT" and bar.anchor[2]>0)
    assert(bar.anchor[2]+bar.width<p.width)
    assert(top>-p.run.anchor[3]+p.run.height and top+bar.height<p.height)
    if detail then
        assert(-detail.anchor[3]>top+bar.height and -detail.anchor[3]+detail.height<p.height)
    end
    local previousRight=0
    for i,tab in ipairs(p.tabs) do
        local x,y=tab.anchor[2],-tab.anchor[3]
        assert(tab.parent==bar and tab.anchor[1]=="TOPLEFT")
        assert(x>=previousRight and x+tab.width<bar.width and y>0 and y+tab.height<bar.height)
        assert(tab.selection.shown==(i==selected))
        previousRight=x+tab.width
    end
end
checkNavigation(2,p.details)
local ore="|Hitem:2770:0|h[Ore]|h"
p.standard.CloseButton:Click()
emit("CHAT_MSG_LOOT","Someone receives loot: "..ore..".")
emit("CHAT_MSG_LOOT","You receive item: "..ore..".")
emit("CHAT_MSG_MONEY","Someone loots 2 Silver")
emit("ZONE_CHANGED_NEW_AREA")
assert(not FarmPulseLootFeed)
emit("CHAT_MSG_LOOT","You receive loot: "..ore..".")
assert(FarmPulseLootFeed and FarmPulseLootFeed.shown and not p.shown)
local idleItem=frames[#frames]
assert(idleItem.parent==FarmPulseLootFeed and idleItem.name.text=="Ore")
emit("CHAT_MSG_MONEY","You loot 2 Silver")
assert(frames[#frames].parent==FarmPulseLootFeed and frames[#frames].name.text=="Coins")
assert(not farm.HasSession() and not FarmPulseDB.session.lootLocation and #farm.History()==0)
SlashCmdList.FARMPULSE()
p.tabs[2]:Click()
assert(FarmPulseDB.view==false and not p.details.shown and p.status.text=="Ready")
checkNavigation(1)
p.run:Click()
assert(p.status.text=="Tracking" and p.run.text=="Pause")
emit("CHAT_MSG_LOOT","You receive loot: |Hitem:2770:0|h[Ore]|hx2.")
emit("CHAT_MSG_MONEY","You loot 2 Silver")
assert(FarmPulseLootFeed.shown and farm.Summary().value==800 and farm.Summary().money==200)
now=7
FarmPulseLootFeed.scripts.OnUpdate()
assert(not FarmPulseLootFeed.shown)
p.tabs[2]:Click()
assert(not p.empty.shown)
p.run:Click()
assert(p.status.text=="Paused" and farm.Elapsed()==7)
emit("CHAT_MSG_LOOT","You receive loot: "..ore.."x3.")
emit("CHAT_MSG_MONEY","You loot 5 Silver")
assert(FarmPulseLootFeed.shown and farm.Summary().quantity==2 and farm.Summary().money==200)
now=60
FarmPulseLootFeed.scripts.OnUpdate()
assert(not FarmPulseLootFeed.shown)
p.run:Click()
now=63
StaticPopupDialogs.FARM_PULSE_FINISH.OnAccept()
assert(#farm.History()==1 and farm.History()[1].total==1000 and farm.History()[1].elapsed==10)
p.tabs[3]:Click()
checkNavigation(3,p.historyDetails)
p.historySpots:Click()
assert(p.historyRate.Text.text=="Avg. gold / h" and not p.historyTime.shown and not p.historySort.shown)
p.historySessions:Click()
p.historySort:Click()
assert(p.historyTime.shown and FarmPulseDB.sortHistoryByRate and p.historySort.text=="Sort: Gold / h")
p.tabs[1]:Click()
assert(not p.details.shown and not p.historyDetails.shown and p.status.text=="Ready")
p.standard.CloseButton:Click()
assert(FarmPulseDB.hidden)
SlashCmdList.FARMPULSE()
assert(p.shown and not FarmPulseDB.hidden and FarmPulseDB.x==42)
print("PASS session, pause, loot valuation, feed expiry, history, navigation and saved settings")

local function closeEnough(a,b) return math.abs(a-b)<0.00001 end
local function checkCenter(frame,x,y)
    local cx,cy=frame:GetCenter()
    local scale=frame:GetEffectiveScale()/UIParent:GetEffectiveScale()
    assert(closeEnough(cx*scale,x) and closeEnough(cy*scale,y))
end
assert(p:GetScale()==1 and FarmPulseDB.scalePercent==100)
local session=FarmPulseDB.session
p.standard.CloseButton:Click()
callbacks["EditMode.Enter"]()
assert(p.shown and FarmPulseDB.hidden)
local slider,reset,done
for _,w in ipairs(frames) do
    if w.template=="MinimalSliderTemplate" then slider=w end
    if w.text=="Reset to 100%" then reset=w end
    if w.text=="Done" then done=w end
end
local editor=slider.parent
assert(editor.shown and editor:GetScale()==1 and slider.min==60 and slider.max==150 and slider.step==5)
local fixedAnchor=editor.anchor
slider:SetValue(75)
assert(p:GetScale()==0.75 and FarmPulseDB.scalePercent==75 and editor.percent.text=="75%")
assert(editor.anchor==fixedAnchor and FarmPulseDB.session==session)
checkCenter(p,1002,570)
p.dragCenter={1100,700}
p.standard.TitleContainer.scripts.OnDragStop()
assert(closeEnough(FarmPulseDB.x,-135) and closeEnough(FarmPulseDB.y,-15))
reset:Click()
assert(p:GetScale()==1 and slider.value==100)
checkCenter(p,825,525)
callbacks["EditMode.Exit"]()
assert(not p.shown and FarmPulseDB.hidden and not editor.shown)
SlashCmdList.FARMPULSE("scale 85%")
assert(not p.shown and FarmPulseDB.scalePercent==85)
SlashCmdList.FARMPULSE("scale")
assert(p.shown and editor.shown and not FarmPulseDB.hidden and slider.value==85)
done:Click()
assert(p.shown and not editor.shown)
p.standard.TitleContainer.scripts.OnMouseUp(p.standard.TitleContainer,"RightButton")
assert(editor.shown)
callbacks["EditMode.Enter"]()
callbacks["EditMode.Exit"]()
assert(p.shown and not editor.shown and not FarmPulseDB.hidden)
for _,case in ipairs({{"12",60},{"999",150},{"83",85}}) do
    SlashCmdList.FARMPULSE("scale "..case[1])
    assert(FarmPulseDB.scalePercent==case[2])
end
checkCenter(p,825,525)
p.standard.CloseButton:Click()
-- Recreate the addon namespace/UI with only character settings carried forward.
EditModeManagerFrame={IsEditModeActive=function() return true end}
assert(loadfile("Panel.lua"))("FarmPulse",farm)
farm.CreatePanel(FarmPulseDB)
assert(FarmPulsePanel.shown and FarmPulseDB.hidden and FarmPulsePanel:GetScale()==0.85)
checkCenter(FarmPulsePanel,825,525)
callbacks["EditMode.Exit"]()
assert(not FarmPulsePanel.shown and FarmPulseDB.hidden)
print("PASS Edit Mode preview, title menu, native slider, reset, bounds, scaled dragging and reload")

p=FarmPulsePanel
SlashCmdList.FARMPULSE()
SlashCmdList.FARMPULSE("layout")
local minimalButton, standardButton
for _,w in ipairs(frames) do
    if w.text=="Minimal" then minimalButton=w end
    if w.text=="Standard" then standardButton=w end
end
minimalButton:Click()
assert(FarmPulseDB.layout=="minimal" and p.mini.shown and not p.standard.shown)
assert(p.width==136 and p.height==152 and p.mini.template=="BackdropTemplate")
assert(p.mini.backdrop.edgeSize==1 and p.mini.backdropColor[4]>0 and p.mini.backdropColor[4]<0.3)
assert(p.mini.borderColor[4]>p.mini.backdropColor[4] and p.mini.borderColor[4]<1)
assert(not p.mini.finish.enabled and not p.mini.reset.enabled)
p.mini.run:Click()
emit("CHAT_MSG_MONEY","You loot 5 Silver")
now=now+30
farm.RefreshPanel()
assert(p.mini.run.text=="Pause" and p.mini.timer.text=="00:00:30")
assert(p.mini.rate.text:find("6g",1,true) and p.mini.total.text:find("05s",1,true))
p.mini.tabs[1]:Click()
assert(p.details.shown and not p.historyDetails.shown)
p.mini.tabs[2]:Click()
assert(p.historyDetails.shown and not p.details.shown)
p.mini.tabs[2]:Click()
assert(p.width==136 and p.height==152)
checkCenter(p,825,525)
local pendingPopup
StaticPopup_Hide=noop
StaticPopup_Show=function(key) pendingPopup=key end
p.mini.finish:Click()
assert(pendingPopup=="FARM_PULSE_FINISH" and farm.IsActive())
p.mini.reset:Click()
assert(pendingPopup=="FARM_PULSE_RESET" and farm.IsActive())
standardButton:Click()
assert(FarmPulseDB.layout=="standard" and p.standard.shown and not p.mini.shown and p.width==380 and p.height==257)
assert(p.timer.text=="00:00:30" and p.run.text=="Pause")
SlashCmdList.FARMPULSE("layout minimal")
assert(loadfile("Panel.lua"))("FarmPulse",farm)
farm.CreatePanel(FarmPulseDB)
assert(FarmPulsePanel.mini.shown and not FarmPulsePanel.standard.shown and FarmPulsePanel.mini.run.text=="Pause")
print("PASS transparent minimal layout, session controls, details, saved layout and switching during a session")
