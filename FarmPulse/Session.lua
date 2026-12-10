local addonName, farm = ...

local function EscapePattern(text)
    return (text:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1"))
end

-- Lua patterns built from the client's translated printf strings.
local function CompileFormat(formatString, anchored)
    if not formatString then return nil end
    local parts, argumentOrder = {}, {}
    local cursor = 1
    while true do
        local first, last, position, kind = formatString:find("%%(%d*%$?)([sd%%])", cursor)
        if not first then break end
        parts[#parts + 1] = EscapePattern(formatString:sub(cursor, first - 1))
        if kind == "%" then
            parts[#parts + 1] = "%%"
        else
            argumentOrder[#argumentOrder + 1] = tonumber(position:match("%d+")) or (#argumentOrder + 1)
            parts[#parts + 1] = kind == "d" and "(%d+)" or "(.+)"
        end
        cursor = last + 1
    end
    parts[#parts + 1] = EscapePattern(formatString:sub(cursor))
    local pattern = table.concat(parts)
    if anchored then pattern = "^" .. pattern .. "$" end
    return function(message)
        local values = { message:match(pattern) }
        local args = {}
        for i, index in ipairs(argumentOrder) do args[index] = values[i] end
        return args[1], args[2]
    end
end

local lootFormats = {}
for _, key in ipairs({
    "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_PUSHED_SELF_MULTIPLE",
    "LOOT_ITEM_BONUS_ROLL_SELF_MULTIPLE",
    "LOOT_ITEM_SELF", "LOOT_ITEM_PUSHED_SELF", "LOOT_ITEM_BONUS_ROLL_SELF",
}) do
    local matcher = CompileFormat(_G[key], true)
    if matcher then
        -- The generic "You receive item" message also covers non-loot rewards.
        lootFormats[#lootFormats + 1] = {
            match = matcher, isLoot = not key:find("PUSHED", 1, true),
            bonusRoll = key:find("BONUS_ROLL", 1, true) ~= nil,
        }
    end
end

local moneyFormats = {}
for _, key in ipairs({
    "YOU_LOOT_MONEY_GUILD", "YOU_LOOT_MONEY_MOD", "YOU_LOOT_MONEY",
    "LOOT_MONEY_SPLIT_GUILD", "LOOT_MONEY_SPLIT_MOD", "LOOT_MONEY_SPLIT",
}) do
    local matcher = CompileFormat(_G[key], true)
    if matcher then
        moneyFormats[#moneyFormats + 1] = { match = matcher, includesBonus = key:sub(-4) == "_MOD" }
    end
end

local gold = CompileFormat(GOLD_AMOUNT, false)
local silver = CompileFormat(SILVER_AMOUNT, false)
local copper = CompileFormat(COPPER_AMOUNT, false)
local resetDungeon = CompileFormat(INSTANCE_RESET_SUCCESS, true)

local function CoinAmount(text, matcher, icon)
    return tonumber(matcher and matcher(text)) or tonumber(text:match("(%d+)%s*|T[^|]-UI%-" .. icon .. "Icon[^|]-|t")) or 0
end

local function ReadCoins(text)
    if not text then return 0 end
    return CoinAmount(text, gold, "Gold") * 10000
         + CoinAmount(text, silver, "Silver") * 100
         + CoinAmount(text, copper, "Copper")
end

local function ReadLootCoins(message)
    for _, format in ipairs(moneyFormats) do
        local amount, extra = format.match(message)
        if amount then
            return ReadCoins(amount) + (format.includesBonus and ReadCoins(extra) or 0)
        end
    end
    return 0
end

local function NewSession()
    return { elapsed = 0, active = false, money = 0, items = {} }
end

local session, startedAt
local requestedItems = {}
local mailboxOpen = false
local mailRequests = {}
local lastMailRequest
local MAIL_RECEIPT_SECONDS = 8

local function PruneMailRequests()
    local now = GetTime()
    for i = #mailRequests, 1, -1 do
        if mailRequests[i].expires <= now then table.remove(mailRequests, i) end
    end
end

-- The single-attachment and whole-letter actions both send asynchronous requests.
-- Remember only the attachments being taken, including replies received after MAIL_CLOSED.
local function RememberMailRequest(mail, slot)
    if not mailboxOpen then return end
    PruneMailRequests()
    local items = {}
    for i = slot or 1, slot or ATTACHMENTS_MAX_RECEIVE or 16 do
        local _, id, _, count = GetInboxItem(mail, i)
        if id and count and count > 0 then items[id] = (items[id] or 0) + count end
    end
    lastMailRequest = { items = items, expires = GetTime() + MAIL_RECEIPT_SECONDS }
    if next(items) then mailRequests[#mailRequests + 1] = lastMailRequest end
end

local function IsMailReceipt(id, quantity)
    if #mailRequests == 0 then return false end
    PruneMailRequests()
    for i, request in ipairs(mailRequests) do
        local remaining = request.items[id]
        if remaining and quantity <= remaining then
            request.items[id] = remaining > quantity and remaining - quantity or nil
            if not next(request.items) then table.remove(mailRequests, i) end
            return true
        end
    end
    return false
end

hooksecurefunc("TakeInboxItem", RememberMailRequest)
hooksecurefunc("AutoLootMailItem", function(mail) RememberMailRequest(mail) end)

local function CurrentLocation()
    local zone = GetRealZoneText()
    if not zone or zone == "" then return end
    local subzone = GetSubZoneText()
    return { zone = zone, spot = subzone and subzone ~= "" and subzone or zone }
end

local function TrackLootLocation()
    if session.multipleSpots then return end
    local location = CurrentLocation()
    if not location then return end
    if not session.lootLocation then
        session.lootLocation = location
    elseif session.lootLocation.zone ~= location.zone or session.lootLocation.spot ~= location.spot then
        session.multipleSpots = true
    end
end

function farm.Elapsed()
    return session.elapsed + (startedAt and math.max(0, GetTime() - startedAt) or 0)
end

function farm.IsActive()
    return session.active
end

local function SaveElapsed()
    session.elapsed = farm.Elapsed()
    if startedAt then startedAt = GetTime() end
end

function farm.ToggleSession()
    if session.active then
        farm.SampleXP()
        SaveElapsed()
        startedAt = nil
        session.active = false
    else
        if not session.startLocation then session.startLocation = CurrentLocation() end
        startedAt = GetTime()
        session.active = true
    end
    farm.TrackSessionXP(session)
    farm.TrackDisenchants(session)
    farm.RefreshPanel()
end

function farm.ResetSession()
    session = NewSession()
    FarmPulseDB.session = session
    startedAt = nil
    farm.TrackSessionXP(session)
    farm.TrackDisenchants(session)
    farm.RefreshPanel()
end

local function GetAuctionAPI()
    return Auctionator and Auctionator.API and Auctionator.API.v1
end

local function Quote(api, item)
    if not api then return nil end
    if api.GetAuctionPriceByItemLink then
        local price = api.GetAuctionPriceByItemLink(addonName, item.link)
        if price and price > 0 then return price end
    end
    if api.GetAuctionPriceByItemID then
        local price = api.GetAuctionPriceByItemID(addonName, item.id)
        if price and price > 0 then return price end
    end
end

local function DescribeItem(api, item, quantity)
    local name, _, quality, _, _, _, _, _, _, icon, vendor, _, _, binding = C_Item.GetItemInfo(item.link)
    local auction
    local pending = not name or vendor == nil
    if pending then
        if not requestedItems[item.id] then
            requestedItems[item.id] = true
            C_Item.RequestLoadItemDataByID(item.id)
        end
    elseif quality and quality > 0 and (binding == 0 or binding == 2 or binding == 3) then
        -- Poor-quality or bound loot uses its vendor price.
        auction = Quote(api, item)
    end
    local unit = math.max(vendor or 0, auction or 0)
    return {
        id = item.id, link = item.link, name = name or item.link:match("|h%[(.-)%]|h") or tostring(item.id),
        icon = icon, quality = quality, quantity = quantity, unit = unit, total = quantity * unit,
        vendor = vendor, auction = auction, pending = pending,
        source = pending and "…" or auction and auction > (vendor or 0) and "AH" or unit > 0 and "Vendor" or "—",
    }
end

function farm.DescribeLoot(item, quantity)
    return DescribeItem(GetAuctionAPI(), item, quantity)
end

function farm.Summary()
    local api = GetAuctionAPI()
    local stats = { rows = {}, quantity = 0, value = 0, money = session.money, pending = 0,
                    auctionator = api and (api.GetAuctionPriceByItemLink or api.GetAuctionPriceByItemID) ~= nil }
    for _, item in pairs(session.items) do
        local row = DescribeItem(api, item, item.quantity)
        if row.pending then stats.pending = stats.pending + item.quantity end
        stats.value = stats.value + row.total
        stats.quantity = stats.quantity + item.quantity
        stats.rows[#stats.rows + 1] = row
    end
    table.sort(stats.rows, function(a, b)
        if a.total ~= b.total then return a.total > b.total end
        if a.name ~= b.name then return a.name < b.name end
        return a.link < b.link
    end)
    return stats
end

function farm.HasSession()
    return session.active or session.elapsed > 0 or session.money > 0 or next(session.items) ~= nil
end

function farm.History()
    return FarmPulseDB.history
end

function farm.FinishSession()
    if not farm.HasSession() then return end
    farm.SampleXP()
    local elapsed = farm.Elapsed()
    local stats = farm.Summary()
    local history = farm.History()
    history[#history + 1] = {
        endedAt = time(),
        elapsed = elapsed,
        total = stats.money + stats.value,
        xp = session.xp > 0 and session.xp or nil,
        xpTime = session.xp > 0 and math.max(0, elapsed - (session.xpStart or 0)) or nil,
        pending = stats.pending,
        location = session.lootLocation or session.startLocation,
        multipleSpots = session.multipleSpots,
    }
    farm.ResetSession()
    farm.RefreshHistory()
end

local function HandleItem(message)
    for _, format in ipairs(lootFormats) do
        local link, quantity = format.match(message)
        if link then
            local key = link:match("|H(item:[^|]+)|h")
            local id = key and tonumber(key:match("^item:(%d+)"))
            if not id then return end
            local received = tonumber(quantity) or 1
            if (not format.bonusRoll and IsMailReceipt(id, received))
                or (not format.isLoot and (not session.active or mailboxOpen)) then
                farm.GearReceipt(id, link, received, nil)
                return
            end
            local item = session.active and session.items[key] or { id = id, link = link, quantity = 0 }
            if session.active then
                item.quantity = item.quantity + received
                session.items[key] = item
                farm.GearReceipt(id, link, received, key)
                TrackLootLocation()
                farm.QueuePanelRefresh()
            end
            if format.isLoot then farm.ShowLoot(farm.DescribeLoot(item, received)) end
            return
        end
    end
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_LOGIN", "PLAYER_LOGOUT", "CHAT_MSG_LOOT", "CHAT_MSG_MONEY",
                         "MAIL_SHOW", "MAIL_CLOSED", "MAIL_SUCCESS", "MAIL_FAILED",
                         "GET_ITEM_INFO_RECEIVED", "ZONE_CHANGED_NEW_AREA", "CHAT_MSG_SYSTEM" }) do
    events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event, message)
    if event == "PLAYER_LOGIN" then
        FarmPulseDB = FarmPulseDB or {}
        FarmPulseDB.history = FarmPulseDB.history or {}
        session = FarmPulseDB.session or NewSession()
        FarmPulseDB.session = session
        if session.active then startedAt = GetTime() end
        farm.TrackSessionXP(session)
        farm.TrackDisenchants(session)
        farm.InitDungeons(FarmPulseDB)
        farm.CreatePanel(FarmPulseDB)
    elseif not session then
        return
    elseif event == "MAIL_SHOW" or event == "MAIL_CLOSED" then
        mailboxOpen = event == "MAIL_SHOW"
        PruneMailRequests()
    elseif event == "MAIL_SUCCESS" or event == "MAIL_FAILED" then
        if event == "MAIL_FAILED" and lastMailRequest then lastMailRequest.items = {} end
        lastMailRequest = nil
    elseif event == "PLAYER_LOGOUT" then
        farm.SampleXP()
        SaveElapsed()
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        if canaccessvalue and not canaccessvalue(message) then return end
        if message and requestedItems[message] then
            farm.RefreshLootItem(message)
            farm.QueuePanelRefresh()
        end
    elseif event == "ZONE_CHANGED_NEW_AREA" then
        farm.QueuePanelRefresh()
    elseif (not canaccessvalue or canaccessvalue(message)) and type(message) == "string" then
        if event == "CHAT_MSG_SYSTEM" then
            if resetDungeon then farm.DungeonReset(resetDungeon(message)) end
        elseif event == "CHAT_MSG_LOOT" then
            HandleItem(message)
        elseif event == "CHAT_MSG_MONEY" then
            local amount = ReadLootCoins(message)
            if amount > 0 then
                if session.active then
                    session.money = session.money + amount
                    TrackLootLocation()
                    farm.QueuePanelRefresh()
                end
                farm.ShowLoot({ name = "Coins", icon = "Interface\\MoneyFrame\\UI-GoldIcon", total = amount })
            end
        end
    end
end)
