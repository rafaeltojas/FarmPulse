local _, farm = ...
local DISENCHANT = 13262
local RECEIPT_WINDOW = 5
local session, carried, arrivals, receipts, cast
local gearByID = {}

local function Readable(value)
    return not canaccessvalue or canaccessvalue(value)
end

local function IsGear(id)
    if gearByID[id] == nil then
        local class = select(6, C_Item.GetItemInfoInstant(id))
        if class then gearByID[id] = class == 2 or class == 4 end -- weapons, armor and jewelry
    end
    return gearByID[id]
end

-- Loot chat and bag links can have different player-level fields. Keep the
-- random suffix so that two differently priced versions never share a receipt.
local function Variant(id, link)
    local suffix = link:match("item:%d+:[^:|]*:[^:|]*:[^:|]*:[^:|]*:[^:|]*:([%-0-9]*)")
    return id .. ":" .. (tonumber(suffix) or 0)
end

local function ReadBags()
    local items, locked, lockCount = {}, nil, 0
    for bag = 0, NUM_BAG_SLOTS do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and Readable(info.itemID) and info.itemID and IsGear(info.itemID)
                and Readable(info.hyperlink) and info.hyperlink then
                local guid = C_Item.GetItemGUID(ItemLocation:CreateFromBagAndSlot(bag, slot))
                if Readable(guid) and guid then
                    items[guid] = Variant(info.itemID, info.hyperlink)
                    if Readable(info.isLocked) and info.isLocked then
                        locked, lockCount = guid, lockCount + 1
                    end
                end
            end
        end
    end
    -- Equipping a drop or moving old equipment into a bag is not a new receipt.
    for slot = 1, 19 do
        local id = GetInventoryItemID("player", slot)
        if Readable(id) and id then
            local guid = C_Item.GetItemGUID(ItemLocation:CreateFromEquipmentSlot(slot))
            if Readable(guid) and guid then items[guid] = true end
        end
    end
    return items, lockCount == 1 and locked or nil
end

local function MatchReceipts()
    local now = GetTime()
    for guid, arrival in pairs(arrivals) do
        if arrival.expires < now then arrivals[guid] = nil end
    end
    for i = #receipts, 1, -1 do
        if receipts[i].expires < now then table.remove(receipts, i) end
    end
    -- When identical copies arrive together, wait for all their messages. If
    -- their origins differ, we cannot prove which instance the player farmed.
    for guid, arrival in pairs(arrivals) do
        local count, first, key, mixed = 0, nil, nil, false
        for i, receipt in ipairs(receipts) do
            if receipt.variant == arrival.variant then
                if not first then first, key = i, receipt.key end
                if receipt.key ~= key then mixed = true end
                count = count + receipt.count
            end
        end
        if first and not mixed then
            local copies = 0
            for _, other in pairs(arrivals) do
                if other.variant == arrival.variant then copies = copies + 1 end
            end
            if copies == count then
                if key then session.gearOrigins[guid] = key end
                arrivals[guid] = nil
                local receipt = receipts[first]
                receipt.count = receipt.count - 1
                if receipt.count == 0 then table.remove(receipts, first) end
            end
        end
    end
end

local function RefreshBags()
    local current, locked = ReadBags()
    for guid, variant in pairs(current) do
        if not carried[guid] and variant ~= true and not session.gearOrigins[guid] then
            arrivals[guid] = { variant = variant, expires = GetTime() + RECEIPT_WINDOW }
        end
    end
    carried = current
    MatchReceipts()
    return locked
end

function farm.TrackDisenchants(current)
    session = current.active and current or nil
    cast, arrivals, receipts = nil, {}, {}
    if session then
        session.gearOrigins = session.gearOrigins or {}
        carried = ReadBags()
    else
        carried = nil
    end
end

function farm.GearReceipt(id, link, count, key)
    if not session or not IsGear(id) then return end
    receipts[#receipts + 1] = { variant = Variant(id, link), key = key,
        count = count, expires = GetTime() + RECEIPT_WINDOW }
    MatchReceipts()
end

local function ReconcileCast()
    if not cast or not cast.succeeded then return end
    if not cast.lootOpen and GetTime() > cast.expires then cast = nil; return end
    local guid = cast.source
    if not guid and cast.locked then
        if carried[cast.locked] then return end
        guid = cast.locked
    elseif not guid then
        -- Some clients omit the item GUID in the loot window. Only conclude
        -- that the input was consumed if exactly one carried item disappeared.
        for previous in pairs(cast.before) do
            if not carried[previous] then
                if guid then return end
                guid = previous
            end
        end
    end
    if not guid then return end
    local key = session.gearOrigins[guid]
    cast = nil
    if not key then return end
    session.gearOrigins[guid] = nil
    local item = session.items[key]
    if not item then return end
    item.quantity = item.quantity - 1
    if item.quantity <= 0 then session.items[key] = nil end
    farm.QueuePanelRefresh()
end

local events = CreateFrame("Frame")
events:RegisterEvent("BAG_UPDATE_DELAYED")
events:RegisterEvent("LOOT_READY")
events:RegisterEvent("LOOT_OPENED")
events:RegisterEvent("LOOT_CLOSED")
for _, event in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_SUCCEEDED",
                         "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED" }) do
    events:RegisterUnitEvent(event, "player")
end
events:SetScript("OnEvent", function(_, event, unit, castGUID, spellID)
    if not session then return end
    if event == "BAG_UPDATE_DELAYED" then
        RefreshBags()
        ReconcileCast()
    elseif event == "LOOT_READY" or event == "LOOT_OPENED" then
        if not cast or (cast.succeeded and GetTime() > cast.expires and not cast.lootOpen) then return end
        for slot = 1, GetNumLootItems() do
            local guid = GetLootSourceInfo(slot)
            if Readable(guid) and guid and cast.before[guid] then
                cast.source, cast.lootOpen = guid, true
                ReconcileCast()
                break
            elseif Readable(guid) and not guid then
                cast.lootOpen = true
            end
        end
    elseif event == "LOOT_CLOSED" then
        if cast then
            if cast.succeeded and cast.lootOpen then cast.expires = GetTime() + RECEIPT_WINDOW end
            cast.lootOpen = false
            RefreshBags()
            ReconcileCast()
        end
    elseif unit == "player" and Readable(spellID) and spellID == DISENCHANT and Readable(castGUID) then
        if event == "UNIT_SPELLCAST_START" then
            local locked = RefreshBags()
            ReconcileCast()
            cast = { id = castGUID, before = carried, locked = locked }
        elseif cast and cast.id == castGUID then
            if event == "UNIT_SPELLCAST_SUCCEEDED" then
                cast.succeeded, cast.expires = true, GetTime() + RECEIPT_WINDOW
                local locked = RefreshBags()
                if locked and cast.before[locked] then cast.locked = cast.locked or locked end
                ReconcileCast()
            else
                cast = nil
            end
        end
    end
end)
