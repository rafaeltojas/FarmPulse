-- Run with Lua 5.1 from the FarmPulse directory.
local farm, frames, now = {}, {}, 0
local function noop() end
local methods = {}
local function widget(name)
    local w = setmetatable({shown=true, enabled=true, scripts={}, events={}, scroll=0}, {__index=methods})
    if name then _G[name] = w end
    return w
end
for _, method in ipairs({"SetPoint","ClearAllPoints","SetFrameStrata","SetClampRectInsets","SetAllPoints",
    "SetMovable","SetClampedToScreen","SetColorTexture","SetTextColor","SetTexture","SetTexCoord",
    "SetAtlas","SetBlendMode","SetJustifyH","SetWordWrap","SetScrollChild","UpdateScrollChildRect",
    "RegisterForDrag","EnableMouse","SetID","SetShadowColor","SetShadowOffset","SetDisabledFontObject",
    "SetTitle","SetPortraitToAsset","SetHyperlink","SetOwner","AddLine","AddDoubleLine","SetNormalFontObject"}) do
    methods[method] = noop
end
function methods:GetCenter() return 100,100 end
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
    if template=="PanelTabButtonTemplate" then
        for _,k in ipairs({"Left","Right","Middle","LeftActive","MiddleActive","RightActive","Text"}) do w[k]=widget() end
    end
    frames[#frames+1]=w
    return w
end
local function emit(event, ...)
    for _,w in ipairs(frames) do if w.events[event] then w.scripts.OnEvent(w,event,...) end end
end
function PanelTemplates_TabResize(w,_,width) w:SetWidth(width) end
function PanelTemplates_SelectTab(w) w:Disable() end
function PanelTemplates_DeselectTab(w) w:Enable() end
function GetTime() return now end
function GetRealZoneText() return "Azshara" end
function GetSubZoneText() return "Legash Encampment" end
time=function() return 1000+now end
date=os.date
UIParent,GameTooltip=widget(),widget()
UIParent:SetSize(1920,1080)
StaticPopupDialogs,SlashCmdList,ITEM_QUALITY_COLORS={},{},{}
C_Timer={After=function(_,fn) fn() end,NewTicker=noop}
LOOT_ITEM_SELF_MULTIPLE="You receive loot: %sx%d."
YOU_LOOT_MONEY="You loot %s"
SILVER_AMOUNT="%d Silver"
C_Item={GetItemInfo=function(link) return "Ore",link,1,50,1,"","",20,"",42,250,0,0,0 end}
Auctionator={API={v1={GetAuctionPriceByItemID=function() return 400 end}}}
FarmPulseDB={expanded=true, x=42, y=30}
for _,m in ipairs({"Session","Minimap","Panel"}) do assert(loadfile(m..".lua"))("FarmPulse",farm) end
emit("PLAYER_LOGIN")
local p=FarmPulsePanel
assert(p.template=="PortraitFrameTemplate" and p.run.template=="UIPanelButtonTemplate")
assert(p.details.template=="InsetFrameTemplate" and p.details.shown and FarmPulseDB.view=="items")
p.tabs[2]:Click()
assert(FarmPulseDB.view==false and not p.details.shown and p.status.text=="Ready")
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
now=60
p.run:Click()
now=63
StaticPopupDialogs.FARM_PULSE_FINISH.OnAccept()
assert(#farm.History()==1 and farm.History()[1].total==1000 and farm.History()[1].elapsed==10)
p.tabs[3]:Click()
p.historySpots:Click()
assert(p.historyRate.Text.text=="Avg. gold / h" and not p.historyTime.shown and not p.historySort.shown)
p.historySessions:Click()
p.historySort:Click()
assert(p.historyTime.shown and FarmPulseDB.sortHistoryByRate and p.historySort.text=="Sort: Gold / h")
p.tabs[1]:Click()
assert(not p.details.shown and not p.historyDetails.shown and p.status.text=="Ready")
p.CloseButton:Click()
assert(FarmPulseDB.hidden)
SlashCmdList.FARMPULSE()
assert(p.shown and not FarmPulseDB.hidden and FarmPulseDB.x==42)
print("PASS session, pause, loot valuation, feed expiry, history, navigation and saved settings")
