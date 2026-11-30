local _, farm = ...

local WIDTH, INSET = 380, 12
local NAV_TOP, NAV_HEIGHT = 215, 32
local COMPACT_HEIGHT = NAV_TOP + NAV_HEIGHT + 10
local MINI_WIDTH, MINI_HEIGHT = 136, 152
local DUNGEON_ACTION_HEIGHT = 22
local ROW_HEIGHT, LIST_HEIGHT = 29, 174
local TABLE_HEADER_HEIGHT, HISTORY_CONTROLS_HEIGHT = 24, 34
local DETAIL_WIDTH = WIDTH - 2 * INSET
local LIST_WIDTH = DETAIL_WIDTH - 24
local ITEM_QTY, ITEM_SOURCE, ITEM_TOTAL = -125, -77, -9
local HISTORY_TIME, HISTORY_TOTAL, HISTORY_RATE = -180, -94, -9
local LOOT_WIDTH, LOOT_ROW_HEIGHT = 313, 24
local LOOT_LIFETIME, LOOT_FADE = 6, 1.25
local LOOT_SCREEN_X, LOOT_SCREEN_Y = 600 / 2560, 536 / 1440
local panel, settings
local scaleEditor, inEditMode
local MIN_SCALE, MAX_SCALE, SCALE_STEP = 60, 150, 5
local rows, historyRows = {}, {}
local lootFeed, activeLoot, reusableLoot = nil, {}, {}
local stats, refreshQueued, lastQuoteAt
local colors = {
    background = {0.088, 0.074, 0.060, 1},
    divider = {0.39, 0.31, 0.19, 0.75},
    tracking = {0.52, 0.87, 0.53, 1},
    muted = {0.80, 0.76, 0.67, 1},
    white = {0.97, 0.94, 0.87, 1},
    gold = {1, 0.82, 0.35, 1},
}
local muted, white = colors.muted, colors.white

local function Money(amount)
    amount = math.floor(math.max(0, amount) + 0.5)
    return string.format("|cffffd275%dg|r |cffc6d4e0%02ds|r |cffe7aa85%02dc|r",
        math.floor(amount / 10000), math.floor(amount / 100) % 100, amount % 100)
end

local function Clock(seconds)
    seconds = math.floor(seconds)
    return string.format("%02d:%02d:%02d", math.floor(seconds / 3600), math.floor(seconds / 60) % 60, seconds % 60)
end

local function HourlyRate(total, elapsed)
    return elapsed >= 1 and total * 3600 / elapsed or 0
end

local function XPText(value)
    if not value then return "—" end
    if value >= 1000000 then return ("%.1fm"):format(value / 1000000) end
    if value >= 1000 then return ("%.1fk"):format(value / 1000) end
    return tostring(math.floor(value + 0.5))
end

local function Text(parent, template, anchor, x, y, color, text, width)
    local label = parent:CreateFontString(nil, "OVERLAY", template)
    label:SetPoint(anchor, parent, anchor, x, y)
    label:SetTextColor(unpack(color))
    label:SetText(text or "")
    if width then
        label:SetWidth(width)
        label:SetJustifyH(anchor:find("RIGHT") and "RIGHT" or "LEFT")
        label:SetWordWrap(false)
    end
    return label
end

local function SetItemColor(label, quality)
    local color = quality and ITEM_QUALITY_COLORS[quality]
    if color then label:SetTextColor(color.r, color.g, color.b)
    else label:SetTextColor(unpack(white)) end
end

local function PositionLoot(row, index)
    row:SetPoint("TOPLEFT", lootFeed, "TOPLEFT", 0, -(index - 1) * LOOT_ROW_HEIGHT)
end

local function UpdateLootFade()
    local now = GetTime()
    local removed
    while activeLoot[1] and activeLoot[1].expires <= now do
        local row = table.remove(activeLoot, 1)
        row:Hide()
        row.pending = nil
        reusableLoot[#reusableLoot + 1] = row
        removed = true
    end
    if #activeLoot == 0 then
        lootFeed:Hide()
        return
    end
    for index, row in ipairs(activeLoot) do
        if removed then PositionLoot(row, index) end
        local remaining = row.expires - now
        if remaining < LOOT_FADE then row:SetAlpha(remaining / LOOT_FADE) end
    end
end

local function CreateLootRow()
    local row = CreateFrame("Frame", nil, lootFeed)
    row:SetSize(LOOT_WIDTH, LOOT_ROW_HEIGHT)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(17, 17)
    row.icon:SetPoint("LEFT", 0, 0)
    row.name = Text(row, "GameFontHighlight", "LEFT", 24, 0, white, nil, 195)
    row.value = Text(row, "GameFontHighlight", "RIGHT", 0, 0, white, nil, 90)
    for _, label in ipairs({row.name, row.value}) do
        label:SetShadowColor(0, 0, 0, 1)
        label:SetShadowOffset(1, -1)
    end
    return row
end

local function SetLootText(row, drop)
    row.pending = drop.pending and drop or nil
    row.name:SetText(drop.name)
    row.value:SetText(drop.pending and "—" or Money(drop.total))
    if drop.link then
        SetItemColor(row.name, drop.quality)
        local icon = drop.icon or C_Item.GetItemIconByID and C_Item.GetItemIconByID(drop.id)
        row.icon:SetTexture(icon or 134400)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    else
        row.name:SetTextColor(unpack(colors.gold))
        row.icon:SetTexture(drop.icon)
        row.icon:SetTexCoord(0, 1, 0, 1)
    end
end

function farm.ShowLoot(drop)
    if not lootFeed then
        lootFeed = CreateFrame("Frame", "FarmPulseLootFeed", UIParent)
        lootFeed:SetSize(LOOT_WIDTH, LOOT_ROW_HEIGHT)
        local function AnchorLootFeed()
            lootFeed:SetPoint("TOPLEFT", UIParent, "TOPLEFT",
                UIParent:GetWidth() * LOOT_SCREEN_X, -UIParent:GetHeight() * LOOT_SCREEN_Y)
        end
        AnchorLootFeed()
        UIParent:HookScript("OnSizeChanged", AnchorLootFeed)
        lootFeed:SetClampedToScreen(true)
        lootFeed:SetFrameStrata("HIGH")
        lootFeed:SetScript("OnUpdate", UpdateLootFade)
    end
    local row = table.remove(reusableLoot) or CreateLootRow()
    SetLootText(row, drop)
    row.expires = GetTime() + LOOT_LIFETIME
    row:SetAlpha(1)
    activeLoot[#activeLoot + 1] = row
    PositionLoot(row, #activeLoot)
    row:Show()
    lootFeed:Show()
end

function farm.RefreshLootItem(id)
    local now = GetTime()
    for _, row in ipairs(activeLoot) do
        local drop = row.pending
        if drop and drop.id == id and now < row.expires then
            SetLootText(row, farm.DescribeLoot(drop, drop.quantity))
        end
    end
end

local function Atlas(parent, layer, name, inset)
    inset = inset or 0
    local texture = parent:CreateTexture(nil, layer)
    texture:SetPoint("TOPLEFT", inset, -inset)
    texture:SetPoint("BOTTOMRIGHT", -inset, inset)
    texture:SetAtlas(name, false)
    return texture
end

local function OpaqueBase(frame)
    local base = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    base:SetAllPoints()
    base:SetColorTexture(unpack(colors.background))
end

local function Button(parent, label, width, height, click)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width, height)
    button:SetText(label)
    button:SetScript("OnClick", click)
    return button
end

local function SetSelected(button, selected)
    if selected then button:LockHighlight() else button:UnlockHighlight() end
end

local function Hint(frame, title, detail)
    frame:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title)
        GameTooltip:AddLine(detail, muted[1], muted[2], muted[3], true)
        GameTooltip:Show()
    end)
    frame:HookScript("OnLeave", function(self)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
end

local function CreateList(parent, emptyText, offset)
    offset = offset or 0
    local heading = CreateFrame("Frame", nil, parent)
    heading:SetPoint("TOPLEFT", 3, -offset-2)
    heading:SetSize(LIST_WIDTH, TABLE_HEADER_HEIGHT)
    local list = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    list:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, 0)
    list:SetSize(LIST_WIDTH, LIST_HEIGHT)
    local content = CreateFrame("Frame", nil, list)
    content:SetSize(LIST_WIDTH, LIST_HEIGHT)
    list:SetScrollChild(content)
    local empty = Text(list, "GameFontHighlightSmall", "CENTER", 0, 0, muted, emptyText)
    return list, content, empty, heading
end

local function UpdateScroll(scroll, content, count)
    local height = math.max(LIST_HEIGHT, count * ROW_HEIGHT)
    content:SetHeight(height)
    scroll:UpdateScrollChildRect()
    scroll:SetVerticalScroll(math.min(scroll:GetVerticalScroll(), height - LIST_HEIGHT))
    if scroll.ScrollBar then scroll.ScrollBar:SetShown(height > LIST_HEIGHT) end
end

local function CanResetDungeons()
    return UnitPopupResetInstancesButtonMixin and UnitPopupResetInstancesButtonMixin:IsEnabled() or false
end

local function RequestDungeonReset()
    if CanResetDungeons() then UnitPopupResetInstancesButtonMixin:OnClick() end
end

local function UpdateHeader()
    local elapsed = farm.Elapsed()
    local total = stats.money + stats.value
    local active = farm.IsActive()
    local hasSession = farm.HasSession()
    local progress = settings.layout == "minimal" and panel.mini.progress or panel.standard.progress
    local daily, slots, wait = farm.DungeonStatus()
    progress.values[1]:SetText(tostring(daily))
    progress.values[2]:SetText(("%d · %02d:%02d"):format(slots, math.floor(wait / 60), wait % 60))
    progress.resetDungeons:SetEnabled(CanResetDungeons())
    if progress.leveling then
        local rate, left, pull, eta = farm.XPStatus(elapsed)
        progress.values[3]:SetText(XPText(rate))
        progress.values[4]:SetText(XPText(left))
        progress.values[5]:SetText(pull and tostring(pull) or "—")
        progress.values[6]:SetText(eta and Clock(eta) or "—")
    end
    if settings.layout == "minimal" then
        local mini = panel.mini
        mini.rate:SetText(elapsed >= 1 and Money(HourlyRate(total, elapsed)) or "—")
        mini.total:SetText(Money(total))
        mini.timer:SetText(Clock(elapsed))
        mini.timer:SetTextColor(unpack(active and colors.tracking or hasSession and colors.gold or muted))
        mini.run:SetText(active and "Pause" or hasSession and "Resume" or "Start")
        mini.finish:SetEnabled(hasSession)
        mini.reset:SetEnabled(hasSession)
        return
    end
    panel.rate:SetText(elapsed >= 1 and Money(HourlyRate(total, elapsed)) or "—")
    panel.timer:SetText(Clock(elapsed))
    local zone = GetRealZoneText()
    local spot = GetSubZoneText()
    panel.zone:SetText(spot and spot ~= "" and spot or zone or "")
    local statusColor = active and colors.tracking or hasSession and colors.gold or muted
    panel.status:SetText(active and "Tracking" or hasSession and "Paused" or "Ready")
    panel.status:SetTextColor(unpack(statusColor))
    panel.run:SetText(active and "Pause" or hasSession and "Resume" or "Start session")
    panel.finish:SetEnabled(hasSession)
    panel.reset:SetEnabled(hasSession)
    panel.total:SetText(Money(total))
    panel.loot:SetText(Money(stats.value))
    panel.cash:SetText(Money(stats.money))
    panel.units:SetText(("%d looted"):format(stats.quantity))
    local source = stats.auctionator and "Auctionator + vendors" or "Vendor prices"
    if stats.pending > 0 then source = source .. "  ·  " .. stats.pending .. " pending" end
    panel.source:SetText(source)
end

local function MakeListRow(content, index)
    local row = CreateFrame("Frame", nil, content)
    row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
    row:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -(index - 1) * ROW_HEIGHT)
    row:SetHeight(ROW_HEIGHT)
    Atlas(row, "BACKGROUND", index % 2 == 0 and "auctionhouse-rowstripe-2" or "auctionhouse-rowstripe-1")
    row.hover = Atlas(row, "BORDER", "auctionhouse-ui-row-highlight")
    row.hover:SetBlendMode("ADD")
    row.hover:Hide()
    row:EnableMouse(true)
    row:SetScript("OnLeave", function(self)
        self.hover:Hide()
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    return row
end

local function MakeRow(index)
    local row = MakeListRow(panel.content, index)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetPoint("LEFT", 9, 0)
    row.icon:SetSize(17, 17)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.name = Text(row, "GameFontHighlightSmall", "LEFT", 33, 0, white, 121)
    row.quantity = Text(row, "GameFontHighlightSmall", "RIGHT", ITEM_QTY, 0, muted, 49)
    row.source = Text(row, "GameFontHighlightSmall", "RIGHT", ITEM_SOURCE, 0, muted, 45)
    row.total = Text(row, "GameFontHighlightSmall", "RIGHT", ITEM_TOTAL, 0, white, 65)
    row:SetScript("OnEnter", function(self)
        local item = self.item
        self.hover:Show()
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink(item.link)
        GameTooltip:AddLine(" ")
        GameTooltip:AddDoubleLine("Vendor per unit", item.vendor and Money(item.vendor) or "—", unpack(muted, 1, 3))
        if item.quality ~= 0 then
            GameTooltip:AddDoubleLine("Auctionator per unit", item.auction and Money(item.auction) or "—", unpack(muted, 1, 3))
        end
        GameTooltip:Show()
    end)
    return row
end

local function UpdateList()
    local items = stats.rows
    panel.empty:SetShown(#items == 0)
    for index, item in ipairs(items) do
        local row = rows[index] or MakeRow(index)
        rows[index] = row
        row.item = item
        row.icon:SetTexture(item.icon or 134400)
        row.name:SetText(item.name)
        SetItemColor(row.name, item.quality)
        row.quantity:SetText("×" .. item.quantity)
        row.source:SetText(item.source)
        row.source:SetTextColor(unpack(item.source == "AH" and colors.tracking
            or (item.source == "Vendor" or item.pending) and colors.gold or muted))
        row.total:SetText(item.pending and "—" or Money(item.total))
        row:Show()
    end
    for i = #items + 1, #rows do rows[i]:Hide() end
    UpdateScroll(panel.list, panel.content, #items)
end

local function GroupHistoryBySpot(history)
    local groups, bySpot = {}, {}
    for index, entry in ipairs(history) do
        local location = entry.location
        local key = "unknown"
        if entry.multipleSpots then
            key = "multiple"
            location = nil
        elseif location then
            key = location.zone .. "\0" .. location.spot
        end
        local group = bySpot[key]
        if not group then
            group = { location = location, multipleSpots = entry.multipleSpots,
                      count = 0, elapsed = 0, total = 0, pending = 0 }
            bySpot[key] = group
            groups[#groups + 1] = group
        end
        group.count = group.count + 1
        group.elapsed = group.elapsed + entry.elapsed
        group.total = group.total + entry.total
        group.pending = group.pending + (entry.pending or 0)
        group.latest = index
    end
    return groups
end

local function HistoryLocationText(entry)
    local location = entry.location
    if location then return location.spot end
    return entry.multipleSpots and "Multiple spots" or "Unknown location"
end

local function MakeHistoryRow(index)
    local row = MakeListRow(panel.historyContent, index)
    row.spot = Text(row, "GameFontHighlightSmall", "LEFT", 9, 6, white, 87)
    row.zone = Text(row, "GameFontHighlightSmall", "LEFT", 9, -7, muted, 87)
    row.duration = Text(row, "GameFontHighlightSmall", "RIGHT", HISTORY_TIME, 0, muted, 56)
    row.total = Text(row, "GameFontHighlightSmall", "RIGHT", HISTORY_TOTAL, 0, white, 80)
    row.rate = Text(row, "GameFontHighlightSmall", "RIGHT", HISTORY_RATE, 0, colors.gold, 80)
    row:SetScript("OnEnter", function(self)
        local entry = self.entry
        local location = entry.location
        self.hover:Show()
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(HistoryLocationText(entry), unpack(white))
        if location and location.zone ~= location.spot then GameTooltip:AddLine(location.zone, unpack(muted, 1, 3)) end
        if entry.multipleSpots then GameTooltip:AddLine("Loot collected in multiple locations", unpack(muted, 1, 3)) end
        if entry.count then
            GameTooltip:AddDoubleLine("Total gold", Money(entry.total), unpack(muted, 1, 3))
            GameTooltip:AddDoubleLine("Total active time", Clock(entry.elapsed), unpack(muted, 1, 3))
        else
            GameTooltip:AddLine("Finished " .. date("%Y-%m-%d %H:%M", entry.endedAt), unpack(muted, 1, 3))
            if entry.xp then
                GameTooltip:AddDoubleLine("Session XP", XPText(entry.xp))
                GameTooltip:AddDoubleLine("XP / hour", XPText(HourlyRate(entry.xp, entry.xpTime or entry.elapsed)))
            end
        end
        if (entry.pending or 0) > 0 then
            GameTooltip:AddLine(entry.pending .. " item units were missing a value when saved", 1, 0.76, 0.38)
        end
        GameTooltip:Show()
    end)
    return row
end

function farm.RefreshHistory()
    if not panel or not panel:IsShown() or settings.view ~= "history" then return end
    local grouped = settings.groupHistoryBySpot == true
    SetSelected(panel.historySessions, not grouped)
    SetSelected(panel.historySpots, grouped)
    panel.historyLocation:SetWidth(LIST_WIDTH + HISTORY_TIME + 9 - (grouped and 0 or 60))
    panel.historyLocation.Text:SetText(grouped and "Spot" or "Location")
    panel.historyTime:SetShown(not grouped)
    panel.historyTotal.Text:SetText(grouped and "Sessions" or "Total gold")
    panel.historySort:SetShown(not grouped)
    panel.historySort:SetText(settings.sortHistoryByRate and "Sort: Gold / h" or "Sort: Recent")
    panel.historyRate.Text:SetText(grouped and "Avg. gold / h" or "Gold / h")

    local history = farm.History()
    local entries = grouped and GroupHistoryBySpot(history) or history
    local order = {}
    for index = #entries, 1, -1 do order[#order + 1] = index end
    if grouped or settings.sortHistoryByRate then
        table.sort(order, function(a, b)
            local first, second = entries[a], entries[b]
            local firstRate = HourlyRate(first.total, first.elapsed)
            local secondRate = HourlyRate(second.total, second.elapsed)
            if firstRate ~= secondRate then return firstRate > secondRate end
            return (first.latest or a) > (second.latest or b)
        end)
    end
    panel.historyEmpty:SetShown(#order == 0)
    for index, savedIndex in ipairs(order) do
        local entry = entries[savedIndex]
        local row = historyRows[index] or MakeHistoryRow(index)
        historyRows[index] = row
        row.entry = entry
        local location = entry.location
        local zone = location and location.zone ~= location.spot and location.zone or ""
        if entry.multipleSpots and not grouped then
            zone = zone ~= "" and zone .. " + others" or "+ other spots"
        end
        row.spot:SetPoint("LEFT", row, "LEFT", 9, zone == "" and 0 or 6)
        row.spot:SetWidth(grouped and 170 or 87)
        row.zone:SetWidth(grouped and 170 or 87)
        row.spot:SetText(HistoryLocationText(entry))
        row.zone:SetText(zone)
        row.duration:SetText(grouped and "" or Clock(entry.elapsed))
        row.total:SetText(grouped and tostring(entry.count) or Money(entry.total))
        row.rate:SetText(entry.elapsed >= 1 and Money(HourlyRate(entry.total, entry.elapsed)) or "—")
        row:Show()
    end
    for i = #order + 1, #historyRows do historyRows[i]:Hide() end
    UpdateScroll(panel.historyList, panel.historyContent, #order)
end

function farm.RefreshPanel()
    if not panel or not panel:IsShown() then return end
    stats = farm.Summary()
    lastQuoteAt = GetTime()
    UpdateHeader()
    if settings.view == "items" then UpdateList() end
end

function farm.QueuePanelRefresh()
    if refreshQueued or not panel or not panel:IsShown() then return end
    refreshQueued = true
    C_Timer.After(0, function()
        refreshQueued = false
        farm.RefreshPanel()
    end)
end

local function MiniOffset()
    if settings.layout ~= "minimal" then return 0, 0 end
    local height = panel.mini and panel.mini:GetHeight() or MINI_HEIGHT
    return (panel:GetWidth() - MINI_WIDTH) / 2, -(panel:GetHeight() - height) / 2
end

local function AnchorPanel()
    local scale = panel:GetScale()
    local dx, dy = MiniOffset()
    panel:ClearAllPoints()
    panel:SetPoint("CENTER", UIParent, "CENTER", (settings.x or 220) / scale + dx, (settings.y or 100) / scale + dy)
end

local function SetView(view)
    settings.view = view
    local minimal = settings.layout == "minimal"
    local leveling = farm.IsLeveling()
    local progress = minimal and panel.mini.progress or panel.standard.progress
    local count = leveling and 6 or 2
    local extra = math.ceil(count / progress.columns) * 16 + 4 + DUNGEON_ACTION_HEIGHT
    progress:SetHeight(extra)
    progress.leveling = leveling
    for index = 3, 6 do
        progress.labels[index]:SetShown(leveling)
        progress.values[index]:SetShown(leveling)
    end
    local base = (minimal and MINI_HEIGHT or COMPACT_HEIGHT) + extra
    if minimal then panel.mini:SetHeight(base) end
    local height = base
    if view then height = height + TABLE_HEADER_HEIGHT + LIST_HEIGHT + INSET end
    if view == "history" then height = height + HISTORY_CONTROLS_HEIGHT end
    panel:SetSize(minimal and not view and MINI_WIDTH or WIDTH, height)
    AnchorPanel()
    panel.standard:SetShown(not minimal)
    panel.mini:SetShown(minimal)
    for _, detail in ipairs({panel.details, panel.historyDetails}) do
        detail:ClearAllPoints()
        detail:SetPoint("TOPLEFT", minimal and 0 or INSET, minimal and -base or -base + 3)
    end
    panel.details:SetShown(view == "items")
    panel.historyDetails:SetShown(view == "history")
    for _, tab in ipairs(panel.tabs) do
        local selected = view == tab.view
        tab.selection:SetShown(selected)
        tab.label:SetTextColor(unpack(selected and colors.gold or muted))
    end
    for _, tab in ipairs(panel.mini.tabs) do
        tab:SetNormalFontObject(tab.view == view and "GameFontHighlightSmall" or "GameFontNormalSmall")
    end
    farm.RefreshPanel()
    farm.RefreshHistory()
end

function farm.RefreshProgressLayout()
    if panel and panel.mini and panel.mini.progress then SetView(settings.view) end
end

local function ProgressBlock(parent, width, columns, x, y)
    local block = CreateFrame("Frame", nil, parent)
    block:SetPoint("TOPLEFT", x, -y)
    block:SetWidth(width)
    block:EnableMouse(true)
    block.columns, block.labels, block.values = columns, {}, {}
    local cell = width / columns
    for index, name in ipairs({"Runs / 24h", "Resets / h", "XP / hour", "XP left", "Last pull", "Level in"}) do
        local col = (index - 1) % columns
        local row = -3 - math.floor((index - 1) / columns) * 16
        if index > 2 then row = row - DUNGEON_ACTION_HEIGHT end
        block.labels[index] = Text(block, "GameFontHighlightSmall", "TOPLEFT", col * cell + 2, row, muted, name)
        local label = Text(block, "GameFontHighlightSmall", "TOPRIGHT", -(columns - col - 1) * cell - 2, row, white)
        block.values[index] = label
    end
    local resetDungeons = Button(block, "Reset dungeons", 118, DUNGEON_ACTION_HEIGHT - 2, RequestDungeonReset)
    resetDungeons:SetPoint("TOP", 0, -2 - math.ceil(2 / columns) * 16)
    resetDungeons:SetMotionScriptsWhileDisabled(true)
    Hint(resetDungeons, "Reset dungeons", "Open the game's confirmation to reset all eligible instances. Leave the instance first. In a group, only the leader can reset.")
    block.resetDungeons = resetDungeons
    block:SetScript("OnEnter", function(self)
        local _, _, _, dungeon = farm.DungeonStatus()
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(dungeon or "Dungeon entries")
        GameTooltip:AddLine("Runs / 24h counts observed dungeon entries on this character.", 1, 1, 1, true)
        GameTooltip:AddLine("Resets / h shows estimated entries left for the current or last dungeon and time until a slot returns.", 1, 1, 1, true)
        if self.leveling then
            GameTooltip:AddLine("XP / hour and time to level use active session time. Last pull shows XP from your last combat.", 1, 1, 1, true)
        end
        GameTooltip:Show()
    end)
    block:SetScript("OnLeave", function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
    return block
end

local function ToggleView(view)
    if settings.view == view then SetView(false)
    else SetView(view) end
end

StaticPopupDialogs.FARM_PULSE_RESET = {
    text = "Discard the current session?",
    button1 = "Reset",
    button2 = "Cancel",
    OnAccept = farm.ResetSession,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

StaticPopupDialogs.FARM_PULSE_FINISH = {
    text = "Finish this session and save it to History?",
    button1 = "Finish",
    button2 = "Cancel",
    OnAccept = farm.FinishSession,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

local function Inset(y, height, parent)
    local card = CreateFrame("Frame", nil, parent or panel.standard, "InsetFrameTemplate")
    card:SetPoint("TOPLEFT", INSET, -y)
    card:SetSize(DETAIL_WIDTH, height)
    OpaqueBase(card)
    Atlas(card, "BACKGROUND", "auctionhouse-background-index", 3)
    return card
end

local function Divider(parent, x)
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetPoint("TOPLEFT", x, -8)
    line:SetPoint("BOTTOMLEFT", x, 8)
    line:SetWidth(1)
    line:SetColorTexture(unpack(colors.divider))
end

local function Metric(card, column, title)
    local width = math.floor(DETAIL_WIDTH / 3)
    local x = (column - 1) * width
    if column > 1 then Divider(card, x) end
    Text(card, "GameFontHighlightSmall", "TOPLEFT", x + 9, -7, column == 1 and colors.gold or muted, title)
    return Text(card, "GameFontHighlight", "BOTTOMLEFT", x + 9, 7, white, nil, width - 16)
end

local function Column(header, title, left, right, align)
    local cell = CreateFrame("Button", nil, header, "ColumnDisplayButtonShortTemplate")
    cell:SetPoint("LEFT", left, 0)
    cell:SetWidth(right - left)
    cell:EnableMouse(false)
    cell.Text:ClearAllPoints()
    cell.Text:SetPoint("LEFT", 4, 0)
    cell.Text:SetPoint("RIGHT", -9, 0)
    cell.Text:SetJustifyH(align or "RIGHT")
    cell.Text:SetText(title)
    return cell
end

local function ApplyScale(percent)
    percent = math.floor((tonumber(percent) or 100) / SCALE_STEP + 0.5) * SCALE_STEP
    percent = math.max(MIN_SCALE, math.min(MAX_SCALE, percent))
    settings.scalePercent = percent
    panel:SetScale(percent / 100)
    AnchorPanel()
    if scaleEditor then
        scaleEditor.percent:SetText(percent .. "%")
        if scaleEditor.slider:GetValue() ~= percent then scaleEditor.slider:SetValue(percent) end
    end
end

local function PositionScaleEditor()
    local x, y = panel:GetCenter()
    if not x then return end
    local scale = panel:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local top = (y + panel:GetHeight() / 2) * scale
    local editorY = top + 8
    if editorY + scaleEditor:GetHeight() > UIParent:GetHeight() then
        editorY = (y - panel:GetHeight() / 2) * scale - scaleEditor:GetHeight() - 8
    end
    scaleEditor:ClearAllPoints()
    scaleEditor:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", x * scale, editorY)
end

local function SetLayout(layout)
    settings.layout = layout
    SetView(false)
    if scaleEditor then
        SetSelected(scaleEditor.standard, layout == "standard")
        SetSelected(scaleEditor.minimal, layout == "minimal")
        if scaleEditor:IsShown() then PositionScaleEditor() end
    end
end

local function ShowScaleEditor()
    panel:Show()
    if not scaleEditor then
        -- Keep the slider at UI scale and stationary while dragging its thumb.
        local editor = CreateFrame("Frame", nil, UIParent, "InsetFrameTemplate")
        editor:SetSize(272, 105)
        editor:SetClampedToScreen(true)
        editor:SetFrameStrata("DIALOG")
        editor:EnableMouse(true)
        OpaqueBase(editor)
        Text(editor, "GameFontNormal", "TOPLEFT", 10, -8, colors.gold, "Farm Pulse scale")
        editor.percent = Text(editor, "GameFontHighlight", "TOPRIGHT", -10, -8, white)
        editor.slider = CreateFrame("Slider", nil, editor, "MinimalSliderTemplate")
        editor.slider:SetPoint("TOPLEFT", 12, -26)
        editor.slider:SetPoint("TOPRIGHT", -12, -26)
        editor.slider:SetMinMaxValues(MIN_SCALE, MAX_SCALE)
        editor.slider:SetValueStep(SCALE_STEP)
        editor.slider:SetScript("OnValueChanged", function(_, value)
            if value ~= settings.scalePercent then ApplyScale(value) end
        end)
        Text(editor, "GameFontNormalSmall", "TOPLEFT", 12, -53, muted, "Layout")
        editor.standard = Button(editor, "Standard", 88, 22, function() SetLayout("standard") end)
        editor.standard:SetPoint("TOPLEFT", 70, -47)
        editor.minimal = Button(editor, "Minimal", 88, 22, function() SetLayout("minimal") end)
        editor.minimal:SetPoint("LEFT", editor.standard, "RIGHT", 4, 0)
        local reset = Button(editor, "Reset to 100%", 110, 22, function() ApplyScale(100) end)
        reset:SetPoint("BOTTOMLEFT", 8, 4)
        local done = Button(editor, "Done", 65, 22, function() editor:Hide() end)
        done:SetPoint("BOTTOMRIGHT", -8, 4)
        scaleEditor = editor
    end
    scaleEditor.percent:SetText(settings.scalePercent .. "%")
    SetSelected(scaleEditor.standard, settings.layout ~= "minimal")
    SetSelected(scaleEditor.minimal, settings.layout == "minimal")
    scaleEditor.slider:SetValue(settings.scalePercent)
    PositionScaleEditor()
    scaleEditor:Show()
end

function farm.CreatePanel(db)
    settings = db
    panel = CreateFrame("Frame", "FarmPulsePanel", UIParent)
    panel:Hide()
    panel:SetSize(WIDTH, COMPACT_HEIGHT)
    panel:SetFrameStrata("MEDIUM")
    panel:SetClampedToScreen(true)
    panel:SetClampRectInsets(-6, 6, 9, -6)
    panel:SetMovable(true)
    ApplyScale(db.scalePercent)
    local standard = CreateFrame("Frame", nil, panel, "PortraitFrameTemplate")
    standard:SetAllPoints(panel)
    panel.standard = standard
    OpaqueBase(standard)
    standard:SetTitle("Farm Pulse")
    standard:SetPortraitToAsset("Interface\\Icons\\INV_Pick_02")
    local function Close() panel:Hide() end
    standard.CloseButton:SetScript("OnClick", Close)

    local drag = CreateFrame("Frame", nil, standard)
    drag:SetPoint("TOPLEFT", 65, -25)
    drag:SetPoint("TOPRIGHT", -15, -25)
    drag:SetHeight(27)
    local mini = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    panel.mini = mini
    mini:SetSize(MINI_WIDTH, MINI_HEIGHT)
    mini:SetPoint("TOPLEFT")
    local solid = "Interface\\Buttons\\WHITE8X8"
    mini:SetBackdrop({
        bgFile = solid, edgeFile = solid, edgeSize = 1,
        insets = {left = 1, right = 1, top = 1, bottom = 1},
    })
    mini:SetBackdropColor(0.055, 0.045, 0.035, 0.23)
    mini:SetBackdropBorderColor(0.72, 0.57, 0.35, 0.62)
    local miniHeader = CreateFrame("Frame", nil, mini)
    miniHeader:SetSize(MINI_WIDTH - 22, 100)
    miniHeader:SetPoint("TOPLEFT")
    for _, handle in ipairs({drag, standard.TitleContainer, miniHeader}) do
        handle:EnableMouse(true)
        handle:RegisterForDrag("LeftButton")
        handle:SetScript("OnDragStart", function() panel:StartMoving() end)
        handle:SetScript("OnDragStop", function()
            panel:StopMovingOrSizing()
            local x, y = panel:GetCenter()
            local centerX, centerY = UIParent:GetCenter()
            if not x or not centerX then return end
            local scale = panel:GetEffectiveScale() / UIParent:GetEffectiveScale()
            local dx, dy = MiniOffset()
            db.x, db.y = (x - dx) * scale - centerX, (y - dy) * scale - centerY
            AnchorPanel()
            if scaleEditor and scaleEditor:IsShown() then PositionScaleEditor() end
        end)
        handle:HookScript("OnMouseUp", function(_, button)
            if button == "RightButton" then ShowScaleEditor() end
        end)
    end
    panel.zone = Text(drag, "GameFontHighlightSmall", "LEFT", 0, 0, muted, nil, 207)
    panel.status = Text(drag, "GameFontNormalSmall", "RIGHT", 0, 0, muted)

    local function MiniLabel(font, x, y, color, text, width)
        local label = Text(mini, font, "TOPLEFT", x, -y, color, text, width)
        label:SetShadowColor(0, 0, 0, 1)
        label:SetShadowOffset(1, -1)
        return label
    end
    MiniLabel("GameFontNormalSmall", 9, 8, colors.gold, "Gold / hour")
    mini.rate = MiniLabel("GameFontNormal", 9, 24, white, nil, MINI_WIDTH - 18)
    MiniLabel("GameFontHighlightSmall", 9, 47, muted, "Total")
    mini.total = MiniLabel("GameFontHighlightSmall", 9, 62, white, nil, MINI_WIDTH - 18)
    MiniLabel("GameFontHighlightSmall", 9, 83, muted, "Time")
    mini.timer = Text(mini, "GameFontHighlightSmall", "TOPRIGHT", -9, -83, muted)
    local controls = CreateFrame("Frame", nil, mini)
    controls:SetSize(MINI_WIDTH, 50)
    controls:SetPoint("BOTTOMLEFT")
    local divider = controls:CreateTexture(nil, "BORDER")
    divider:SetPoint("TOPLEFT", 9, 0)
    divider:SetSize(MINI_WIDTH - 18, 1)
    divider:SetColorTexture(0.72, 0.57, 0.35, 0.35)
    miniHeader:SetScript("OnEnter", function(self)
        if not stats then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Farm Pulse")
        local spot = GetSubZoneText()
        GameTooltip:AddDoubleLine(spot and spot ~= "" and spot or GetRealZoneText() or "",
            farm.IsActive() and "Tracking" or farm.HasSession() and "Paused" or "Ready")
        GameTooltip:AddDoubleLine("Item value", Money(stats.value))
        GameTooltip:AddDoubleLine("Looted coins", Money(stats.money))
        GameTooltip:AddDoubleLine("Units looted", tostring(stats.quantity))
        GameTooltip:AddLine(stats.auctionator and "Auctionator + vendors" or "Vendor prices", unpack(muted, 1, 3))
        if stats.pending > 0 then GameTooltip:AddLine(stats.pending .. " pending prices", unpack(colors.gold, 1, 3)) end
        GameTooltip:AddLine("Drag to move · Right-click for layout and scale", unpack(muted, 1, 3))
        GameTooltip:Show()
    end)
    miniHeader:SetScript("OnLeave", function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
    local function MiniButton(title, x, y, width, click, parent)
        local button = CreateFrame("Button", nil, parent or controls)
        button:SetSize(width, 20)
        button:SetPoint("TOPLEFT", x, -y)
        button:SetNormalFontObject("GameFontNormalSmall")
        button:SetHighlightFontObject("GameFontHighlightSmall")
        button:SetDisabledFontObject("GameFontDisableSmall")
        button:SetText(title)
        button:SetScript("OnClick", click)
        return button
    end
    mini.close = MiniButton("×", MINI_WIDTH - 22, 2, 20, Close, mini)
    mini.run = MiniButton("Start", 3, 3, 48, farm.ToggleSession)

    local summary = Inset(55, 55)
    Divider(summary, 222)
    Text(summary, "GameFontNormalSmall", "TOPLEFT", 11, -7, colors.gold, "Gold / hour")
    panel.rate = Text(summary, "GameFontNormalLarge", "BOTTOMLEFT", 11, 8, white, nil, 201)
    Text(summary, "GameFontNormalSmall", "TOPRIGHT", -11, -7, muted, "Session time")
    panel.timer = Text(summary, "GameFontNormalLarge", "BOTTOMRIGHT", -11, 8, white)
    local metrics = Inset(113, 43)
    panel.total = Metric(metrics, 1, "Estimated total")
    panel.loot = Metric(metrics, 2, "Item value")
    panel.cash = Metric(metrics, 3, "Looted coins")
    panel.source = Text(standard, "GameFontHighlightSmall", "TOPLEFT", INSET + 3, -164, muted, nil, 247)
    panel.units = Text(standard, "GameFontHighlightSmall", "TOPRIGHT", -INSET - 3, -164, white, nil, 95)

    panel.run = Button(standard, "Start session", 148, 27, farm.ToggleSession)
    panel.run:SetPoint("TOPLEFT", INSET, -182)
    local function Save()
        StaticPopup_Hide("FARM_PULSE_RESET")
        StaticPopup_Show("FARM_PULSE_FINISH")
    end
    panel.finish = Button(standard, "Save session", 123, 27, Save)
    mini.finish = MiniButton("Save", 51, 3, 37, Save)
    panel.finish:SetPoint("LEFT", panel.run, "RIGHT", 7, 0)
    Hint(panel.finish, "Save session", "Finish tracking and save these results to History.")
    local function Reset()
        StaticPopup_Hide("FARM_PULSE_FINISH")
        StaticPopup_Show("FARM_PULSE_RESET")
    end
    panel.reset = Button(standard, "Reset", 71, 27, Reset)
    mini.reset = MiniButton("Reset", 88, 3, 45, Reset)
    panel.reset:SetPoint("TOPRIGHT", -INSET, -182)
    Hint(panel.reset, "Reset session", "Discard the current session.")

    local navigation = Inset(NAV_TOP, NAV_HEIGHT)
    local items = MiniButton("Items", 5, 25, 61, function() ToggleView("items") end)
    local history = MiniButton("History", 68, 25, 63, function() ToggleView("history") end)
    items.view, history.view = "items", "history"
    mini.tabs = {items, history}
    local tabWidth = (DETAIL_WIDTH - 8) / 3
    panel.tabs = {}
    for index, entry in ipairs({{false, "Session"}, {"items", "Items"}, {"history", "History"}}) do
        local view, title = unpack(entry)
        local x = 4 + (index - 1) * tabWidth
        if index > 1 then Divider(navigation, x) end
        local tab = CreateFrame("Button", "FarmPulseViewTab" .. index, navigation)
        tab:SetPoint("TOPLEFT", x, -4)
        tab:SetSize(tabWidth, NAV_HEIGHT - 8)
        tab:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        tab.selection = Atlas(tab, "ARTWORK", "auctionhouse-nav-button-select")
        tab.selection:SetBlendMode("ADD")
        tab.label = Text(tab, "GameFontHighlight", "CENTER", 0, 0, muted, title)
        tab.view = view
        tab:SetScript("OnClick", function() ToggleView(view) end)
        panel.tabs[index] = tab
    end

    mini.progress = ProgressBlock(mini, MINI_WIDTH - 14, 1, 7, 101)
    standard.progress = ProgressBlock(standard, DETAIL_WIDTH, 2, INSET, COMPACT_HEIGHT - 5)
    local detailHeight = TABLE_HEADER_HEIGHT + LIST_HEIGHT
    panel.details = Inset(COMPACT_HEIGHT - 3, detailHeight + 7, panel)
    local itemsHeading
    panel.list, panel.content, panel.empty, itemsHeading = CreateList(panel.details, "Loot an item while tracking to see it here.")
    local qtyEnd, sourceEnd = LIST_WIDTH + ITEM_QTY + 9, LIST_WIDTH + ITEM_SOURCE + 9
    Column(itemsHeading, "Item", 0, qtyEnd - 48, "LEFT")
    Column(itemsHeading, "Qty", qtyEnd - 48, qtyEnd)
    Column(itemsHeading, "Source", qtyEnd, sourceEnd)
    Column(itemsHeading, "Total value", sourceEnd, LIST_WIDTH)

    panel.historyDetails = Inset(COMPACT_HEIGHT - 3, detailHeight + HISTORY_CONTROLS_HEIGHT + 7, panel)
    local function ShowGrouped(grouped)
        db.groupHistoryBySpot = grouped
        panel.historyList:SetVerticalScroll(0)
        farm.RefreshHistory()
    end
    panel.historySessions = Button(panel.historyDetails, "Sessions", 80, 25, function() ShowGrouped(false) end)
    panel.historySessions:SetPoint("TOPLEFT", 5, -4)
    panel.historySpots = Button(panel.historyDetails, "By spot", 80, 25, function() ShowGrouped(true) end)
    panel.historySpots:SetPoint("LEFT", panel.historySessions, "RIGHT", 5, 0)
    panel.historySort = Button(panel.historyDetails, "Sort: Recent", 105, 25, function()
        db.sortHistoryByRate = not db.sortHistoryByRate
        panel.historyList:SetVerticalScroll(0)
        farm.RefreshHistory()
    end)
    panel.historySort:SetPoint("TOPRIGHT", -5, -4)
    Hint(panel.historySort, "Sort sessions", "Switch between newest first and highest gold per hour.")
    local historyHeading
    panel.historyList, panel.historyContent, panel.historyEmpty, historyHeading =
        CreateList(panel.historyDetails, "Save a session to see it here.", HISTORY_CONTROLS_HEIGHT)
    local timeEnd, totalEnd = LIST_WIDTH + HISTORY_TIME + 9, LIST_WIDTH + HISTORY_TOTAL + 9
    panel.historyLocation = Column(historyHeading, "Location", 0, timeEnd - 60, "LEFT")
    panel.historyTime = Column(historyHeading, "Time", timeEnd - 60, timeEnd)
    panel.historyTotal = Column(historyHeading, "Total gold", timeEnd, totalEnd)
    panel.historyRate = Column(historyHeading, "Gold / h", totalEnd, LIST_WIDTH)

    if db.view == nil then db.view = db.expanded and "items" or false end
    SetView(db.view)
    panel:SetScript("OnShow", function()
        if not inEditMode then db.hidden = false end
        farm.RefreshPanel()
        farm.RefreshHistory()
    end)
    panel:SetScript("OnHide", function()
        if not inEditMode then db.hidden = true end
        if scaleEditor then scaleEditor:Hide() end
    end)
    if not db.hidden then panel:Show() end
    local function EnterEditMode()
        inEditMode = true
        ShowScaleEditor()
    end
    local function ExitEditMode()
        if not inEditMode then return end
        scaleEditor:Hide()
        panel:SetShown(not db.hidden)
        inEditMode = false
    end
    if EventRegistry then
        EventRegistry:RegisterCallback("EditMode.Enter", EnterEditMode, panel)
        EventRegistry:RegisterCallback("EditMode.Exit", ExitEditMode, panel)
        if EditModeManagerFrame and EditModeManagerFrame:IsEditModeActive() then EnterEditMode() end
    end
    C_Timer.NewTicker(1, function()
        if not panel:IsShown() then return end
        local progress = settings.layout == "minimal" and panel.mini.progress or panel.standard.progress
        if progress.leveling ~= farm.IsLeveling() then SetView(settings.view); return end
        if GetTime() - lastQuoteAt >= 8 then farm.RefreshPanel()
        else UpdateHeader() end
    end)
end

SLASH_FARMPULSE1 = "/farmpulse"
SlashCmdList.FARMPULSE = function(message)
    if not panel then return end
    local command, value = (message or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if command == "scale" then
        if value == "" then ShowScaleEditor()
        elseif value:match("^%d+%%?$") then ApplyScale(tonumber((value:gsub("%%", ""))))
        else print("Farm Pulse: /farmpulse scale [60-150]") end
    elseif command == "layout" then
        if value == "minimal" or value == "standard" then SetLayout(value)
        else ShowScaleEditor() end
    else
        panel:SetShown(not panel:IsShown())
    end
end

farm.RegisterMinimapLauncher("Farm Pulse", "Interface\\Icons\\INV_Pick_02", 180,
    "FarmPulseDB", SlashCmdList.FARMPULSE)
