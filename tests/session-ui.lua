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
    "RegisterForDrag","EnableMouse","SetID","SetShadowColor","SetShadowOffset","SetDisabledFontObject","SetMotionScriptsWhileDisabled",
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
methods.RegisterUnitEvent = methods.RegisterEvent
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
local level, xp, maxXP, dungeon, npc = 60, 0, 0, nil, nil
local mayResetGroup = true
UnitPopupResetInstancesButtonMixin = {
    IsEnabled = function() return not dungeon and mayResetGroup end,
    OnClick = function() StaticPopup_Show("CONFIRM_RESET_INSTANCES") end,
}
function UnitLevel() return level end
function GetMaxPlayerLevel() return 60 end
function UnitXP() return xp end
function UnitXPMax() return maxXP end
function UnitAffectingCombat() return false end
function UnitGUID() return npc end
function GetInstanceInfo()
    if dungeon then return dungeon[1],dungeon[2],1,nil,5,nil,nil,dungeon[3] end
    return "Azshara","none",0,nil,0,nil,nil,1
end
INSTANCE_RESET_SUCCESS="%s has been reset."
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
local attachments, bags = {}, {}
NUM_BAG_SLOTS = 4
ItemLocation = { CreateFromBagAndSlot = function(_, bag, slot) return bags[bag][slot] end }
C_Container = {
    GetContainerNumSlots = function(bag) return bag == 0 and 16 or 0 end,
    GetContainerItemInfo = function(bag, slot) return bags[bag] and bags[bag][slot] end,
}
function GetInventoryItemID() end
local lootSource
function GetNumLootItems() return 1 end
function GetLootSourceInfo() return lootSource, 1 end
ATTACHMENTS_MAX_RECEIVE = 16
function GetInboxItem(mail, slot)
    local item = attachments[mail] and attachments[mail][slot]
    if item then return "Item", item[1], 42, item[2] end
end
TakeInboxItem, AutoLootMailItem = noop, noop
function hooksecurefunc(name, hook)
    local original = _G[name]
    _G[name] = function(...) original(...); hook(...) end
end
LOOT_ITEM_SELF_MULTIPLE="You receive loot: %sx%d."
LOOT_ITEM_SELF="You receive loot: %s."
LOOT_ITEM_PUSHED_SELF="You receive item: %s."
LOOT_ITEM_PUSHED_SELF_MULTIPLE="You receive item: %sx%d."
LOOT_ITEM_BONUS_ROLL_SELF="Bonus loot: %s."
YOU_LOOT_MONEY="You loot %s"
SILVER_AMOUNT="%d Silver"
C_Item={GetItemInfo=function(link) return "Ore",link,1,50,1,"","",20,"",42,250,0,0,0 end}
C_Item.GetItemInfoInstant = function(id) return id, nil, nil, nil, nil, id == 1001 and 4 or 7 end
C_Item.GetItemGUID = function(location) return location.guid end
Auctionator={API={v1={GetAuctionPriceByItemID=function() return 400 end}}}
FarmPulseDB={expanded=true, x=42, y=30}
for _,m in ipairs({"Progress","Disenchant","Session","Minimap","Panel"}) do assert(loadfile(m..".lua"))("FarmPulse",farm) end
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
assert(p.width==136 and p.height==210 and p.mini.template=="BackdropTemplate")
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
assert(p.width==136 and p.height==210)
checkCenter(p,825,525)
local pendingPopup
StaticPopup_Hide=noop
StaticPopup_Show=function(key) pendingPopup=key end
p.mini.finish:Click()
assert(pendingPopup=="FARM_PULSE_FINISH" and farm.IsActive())
p.mini.reset:Click()
assert(pendingPopup=="FARM_PULSE_RESET" and farm.IsActive())
p.mini.progress.resetDungeons:Click()
assert(pendingPopup=="CONFIRM_RESET_INSTANCES" and farm.IsActive() and farm.Elapsed()==30)
standardButton:Click()
assert(FarmPulseDB.layout=="standard" and p.standard.shown and not p.mini.shown and p.width==380 and p.height==299)
pendingPopup=nil
mayResetGroup=false -- Lost permission since the last panel update.
p.standard.progress.resetDungeons:Click()
assert(not pendingPopup)
farm.RefreshPanel()
assert(not p.standard.progress.resetDungeons.enabled)
mayResetGroup=true
farm.RefreshPanel()
p.standard.progress.resetDungeons:Click()
assert(pendingPopup=="CONFIRM_RESET_INSTANCES" and farm.IsActive())
assert(p.timer.text=="00:00:30" and p.run.text=="Pause")
SlashCmdList.FARMPULSE("layout minimal")
assert(loadfile("Panel.lua"))("FarmPulse",farm)
farm.CreatePanel(FarmPulseDB)
assert(FarmPulsePanel.mini.shown and not FarmPulsePanel.standard.shown and FarmPulsePanel.mini.run.text=="Pause")
print("PASS transparent minimal layout, session controls, details, saved layout and switching during a session")

p=FarmPulsePanel
assert(not p.mini.progress.labels[3].shown)
level,xp,maxXP=10,900,1000
farm.ResetSession()
farm.RefreshProgressLayout()
assert(p.mini.progress.labels[6].shown and p.height==274)
farm.ToggleSession()
emit("PLAYER_REGEN_DISABLED")
xp=970
emit("PLAYER_XP_UPDATE","player")
xp=20
emit("PLAYER_XP_UPDATE","player") -- XP wrapped before the level event.
level,maxXP=11,1200
emit("PLAYER_LEVEL_UP",11)
emit("PLAYER_REGEN_ENABLED")
xp=30
emit("PLAYER_XP_UPDATE","player")
now=now+60
xp=50
emit("PLAYER_XP_UPDATE","player") -- quest outside combat
local rate,left,pull,eta=farm.XPStatus(farm.Elapsed())
assert(rate==9000 and left==1150 and pull==130 and eta==460)
farm.RefreshPanel()
assert(p.mini.progress.values[3].text=="9.0k" and p.mini.progress.values[4].text==("%.1fk"):format(left/1000))
farm.ToggleSession()
xp=250
emit("PLAYER_XP_UPDATE","player")
now=now+200
assert(FarmPulseDB.session.xp==150)
farm.ToggleSession()
assert(farm.XPStatus(farm.Elapsed())==9000)
farm.FinishSession()
assert(farm.History()[#farm.History()].xp==150)
-- Dungeon tracking continues with no active farm session.
local dm={"Dire Maul","party",429}
local function zone(place)
    dungeon,npc=place,nil
    emit("PLAYER_ENTERING_WORLD")
    emit("ZONE_CHANGED_NEW_AREA")
end
local function checkRuns(day,slots,wait)
    local d,s,t=farm.DungeonStatus()
    assert(d==day and s==slots and t==wait, ("dungeon counts: %d, %d, %d"):format(d,s,t))
end
zone({"Warsong Gulch","pvp",489})
zone({"Molten Core","raid",409})
checkRuns(0,5,0)
zone(dm)
npc="Creature-0-1-429-111-123-456"
emit("PLAYER_TARGET_CHANGED")
checkRuns(1,4,3600)
farm.RefreshPanel()
assert(not p.mini.progress.resetDungeons.enabled)
zone(nil)
pendingPopup=nil
p.mini.progress.resetDungeons:Click()
assert(pendingPopup=="CONFIRM_RESET_INSTANCES" and not farm.IsActive())
checkRuns(1,4,3600)
emit("CHAT_MSG_SYSTEM","Cannot reset Dire Maul.")
zone(dm)
farm.InitDungeons(FarmPulseDB) -- Reload in the same dungeon.
checkRuns(1,4,3600)
zone(nil)
zone(dm)
npc="Creature-0-1-429-222-123-777"
emit("NAME_PLATE_UNIT_ADDED","nameplate1")
checkRuns(2,3,3600)
zone(nil)
zone(dm)
npc="Creature-0-1-429-111-123-555"
emit("PLAYER_TARGET_CHANGED")
checkRuns(2,3,3600)
for i=3,5 do
    zone(nil)
    p.mini.progress.resetDungeons:Click()
    emit("CHAT_MSG_SYSTEM","Dire Maul has been reset.")
    checkRuns(i-1,6-i,3600)
    emit("CHAT_MSG_SYSTEM","Dire Maul has been reset.")
    zone(dm)
end
checkRuns(5,0,3600)
zone({"Scholomance","party",289})
checkRuns(6,4,3600)
zone(dm)
checkRuns(6,0,3600)
farm.ResetSession()
now=now+3600
checkRuns(6,5,0)
now=now+82800
checkRuns(0,5,0)
print("PASS XP rollover, combat and session boundaries, level cap, rolling dungeon windows, resets, re-entry and reload")

-- Drive the same mailbox calls used by the client and check both consumers of loot.
local feed = {}
farm.ShowLoot = function(item) feed[#feed + 1] = item end
local cloth = "|Hitem:14047:0|h[Runecloth]|h"
farm.ResetSession()
farm.ToggleSession()
attachments[1] = { [1]={14047, 20} }
emit("MAIL_SHOW")
TakeInboxItem(1, 1)
emit("CHAT_MSG_LOOT", "You receive item: "..cloth.."x20.")
assert(farm.Summary().quantity == 0, "Auction House mail counted towards an active session")
attachments[2] = { [1]={2770, 2}, [4]={14047, 3} }
AutoLootMailItem(2)
emit("CHAT_MSG_LOOT", "You receive loot: "..ore.."x2.")
emit("MAIL_CLOSED")
emit("CHAT_MSG_LOOT", "You receive loot: "..cloth.."x3.")
assert(farm.Summary().value == 0 and not FarmPulseDB.session.lootLocation and #feed == 0,
    "Mail leaked into session value, farm location or loot feed")
emit("CHAT_MSG_LOOT", "You receive loot: "..cloth.."x3.")
assert(farm.Summary().quantity == 3 and #feed == 1, "Actual loot of the same item was lost")
farm.ToggleSession()
emit("MAIL_SHOW")
TakeInboxItem(1, 1)
emit("CHAT_MSG_LOOT", "You receive loot: "..cloth.."x20.")
assert(#feed == 1, "Mail appeared in the paused loot feed")
TakeInboxItem(1, 1)
emit("MAIL_FAILED")
emit("MAIL_CLOSED")
emit("CHAT_MSG_LOOT", "You receive loot: "..cloth.."x20.")
assert(farm.Summary().quantity == 3 and #feed == 2, "Failed collection suppressed real loot")
farm.ToggleSession()
emit("MAIL_SHOW")
AutoLootMailItem(2)
emit("CHAT_MSG_LOOT", "Bonus loot: "..ore..".")
emit("MAIL_SUCCESS")
TakeInboxItem(1, 1)
emit("MAIL_FAILED")
emit("MAIL_CLOSED")
emit("CHAT_MSG_LOOT", "You receive item: "..ore.."x2.")
assert(farm.Summary().quantity == 4 and #feed == 3,
    "A bonus roll or a later failed withdrawal interfered with an earlier attachment")
now = now + 15
emit("CHAT_MSG_LOOT", "You receive loot: "..cloth.."x3.")
emit("CHAT_MSG_LOOT", "You receive item: "..ore..".")
assert(farm.Summary().quantity == 8 and #feed == 4, "An old mail request suppressed later loot")
print("PASS auction mail, bulk attachments, delayed chat, paused feed and genuine loot")

local gearLink = "|Hitem:1001:0|h[Farmed Boots]|h"
local dust = "|Hitem:10940:0|h[Strange Dust]|h"
local function boots(guid)
    return { itemID = 1001, hyperlink = gearLink, guid = guid }
end
local function receive(link, count)
    emit("CHAT_MSG_LOOT", "You receive loot: "..link..(count and ("x"..count) or "")..".")
end
local function castEvent(event, id)
    emit("UNIT_SPELLCAST_"..event, "player", id, 13262)
end
Auctionator.API.v1.GetAuctionPriceByItemID = function(_, id) return id == 1001 and 30000 or 5000 end
farm.ResetSession()
bags[0] = { boots("Item-old") }
farm.ToggleSession()
receive(gearLink)
bags[0][2] = boots("Item-A")
emit("BAG_UPDATE_DELAYED")
bags[0][3] = boots("Item-B")
emit("BAG_UPDATE_DELAYED")
receive(gearLink) -- bag notification can also come before loot chat
assert(farm.Summary().value == 60000)
castEvent("START", "cancelled")
castEvent("INTERRUPTED", "cancelled")
castEvent("SUCCEEDED", "cancelled")
assert(farm.Summary().value == 60000)

-- A successful disenchant of an identical pre-session item must leave both
-- farmed copies alone. Keep the normal treatment of materials actually looted.
lootSource = "Item-old"
castEvent("START", "old")
emit("LOOT_READY")
castEvent("SUCCEEDED", "old")
bags[0][1] = nil
emit("BAG_UPDATE_DELAYED")
receive(dust)
emit("LOOT_CLOSED")
assert(farm.Summary().value == 65000 and farm.Summary().quantity == 3)

-- Delayed manual loot, repeated loot events, and an interrupted cast above.
lootSource = "Item-A"
castEvent("START", "new")
castEvent("SUCCEEDED", "new")
emit("LOOT_READY")
emit("LOOT_OPENED")
now = now + 25
bags[0][2] = nil
receive(dust, 2)
emit("BAG_UPDATE_DELAYED")
emit("LOOT_CLOSED")
assert(farm.Summary().value == 45000 and farm.Summary().quantity == 4)

-- Restore a saved active session as at /reload. The loot source is missing,
-- and the input leaves the bag before the cast success event.
emit("PLAYER_LOGIN")
lootSource = nil
castEvent("START", "fallback")
bags[0][3] = nil
emit("BAG_UPDATE_DELAYED")
receive(dust)
castEvent("SUCCEEDED", "fallback")
castEvent("SUCCEEDED", "fallback")
emit("LOOT_CLOSED")
local after = farm.Summary()
assert(after.quantity == 4 and after.value == 20000 and #after.rows == 1 and after.rows[1].id == 10940)
farm.FinishSession()
assert(farm.History()[#farm.History()].total == 20000)

-- Starting another session, selling and cancelled casts do not remove loot.
farm.ToggleSession()
receive(gearLink)
bags[0][1] = boots("Item-sale")
emit("BAG_UPDATE_DELAYED")
castEvent("START", "failed")
castEvent("FAILED", "failed")
bags[0][1] = nil
emit("BAG_UPDATE_DELAYED")
assert(farm.Summary().value == 30000)
farm.ToggleSession()
castEvent("START", "paused")
receive(dust)
castEvent("SUCCEEDED", "paused")
assert(farm.Summary().value == 30000)
-- Lock fallback when two items leave the bags during a manual loot window.
farm.ResetSession()
farm.ToggleSession()
bags[0][1], bags[0][2] = boots("Item-C"), boots("Item-D")
receive(gearLink, 2)
emit("BAG_UPDATE_DELAYED")
bags[0][2].isLocked = true
castEvent("START", "slow")
castEvent("SUCCEEDED", "slow")
emit("LOOT_OPENED")
now = now + 60
bags[0][1], bags[0][2] = nil, nil
emit("LOOT_CLOSED")
receive(dust, 2)
assert(farm.Summary().value == 40000 and farm.Summary().quantity == 3)
assert(FarmPulseDB.session.gearOrigins["Item-C"] and not FarmPulseDB.session.gearOrigins["Item-D"])
farm.ResetSession()
print("PASS disenchant valuation, identical bag copies, loot and cast ordering, cancellation, reload and saved totals")
