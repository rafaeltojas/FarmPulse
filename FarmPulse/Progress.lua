local _, farm = ...
local session, previousLevel, previousXP, previousMax
local pullXP, pullEnded
local dungeons, currentRun, confirmedCopy
local events = CreateFrame("Frame")

function farm.IsLeveling()
    local cap = GetMaxPlayerLevel and GetMaxPlayerLevel() or 60
    local level = UnitLevel("player")
    return level > 0 and level < (cap > 0 and cap or 60)
end

function farm.TrackSessionXP(newSession)
    session = newSession
    if session.xp == nil then
        session.xp = 0
        session.xpStart = farm.Elapsed()
    end
    previousLevel, previousXP, previousMax = UnitLevel("player"), UnitXP("player"), UnitXPMax("player")
    pullXP = session.active and UnitAffectingCombat("player") and 0 or nil
    pullEnded = nil
end

function farm.SampleXP()
    if not session or not session.active then return end
    local level, xp, maximum = UnitLevel("player"), UnitXP("player"), UnitXPMax("player")
    if level < 1 or (maximum <= 0 and farm.IsLeveling()) then return end
    if previousLevel < 1 or previousMax <= 0 then
        previousLevel, previousXP, previousMax = level, xp, maximum
        return
    end
    local delta = 0
    if previousLevel == level then
        if not farm.IsLeveling() then return end
        -- The XP bar can wrap before UnitLevel changes, or temporarily return zero.
        if xp < previousXP or (previousMax > 0 and maximum ~= previousMax) then return end
        delta = xp - previousXP
    elseif level == previousLevel + 1 and previousMax > 0 then
        if farm.IsLeveling() and maximum == previousMax and xp >= previousXP then return end
        delta = math.max(0, previousMax - previousXP) + (farm.IsLeveling() and xp or 0)
    end
    previousLevel, previousXP, previousMax = level, xp, maximum
    if delta <= 0 then return end
    session.xp = session.xp + delta
    if pullXP and (not pullEnded or GetTime() - pullEnded <= 0.5) then
        pullXP = pullXP + delta
        if pullEnded then session.lastPullXP = pullXP end
    end
end

function farm.XPStatus(elapsed)
    local measured = elapsed - (session.xpStart or 0)
    local rate = measured >= 1 and session.xp * 3600 / measured or 0
    local maximum = UnitXPMax("player")
    local left = maximum > 0 and math.max(0, maximum - UnitXP("player")) or nil
    return rate, left, session.lastPullXP, left and rate > 0 and left * 3600 / rate or nil
end

-- The instance API identifies a dungeon map, not a specific copy. Combine the
-- visit, confirmed reset messages and NPC instance identifiers when available.
local function prune(now)
    for i = #dungeons.runs, 1, -1 do
        if now - dungeons.runs[i].at >= 86400 then table.remove(dungeons.runs, i) end
    end
end

local function newRun(map, name)
    local run = {map = map, name = name, at = time()}
    table.insert(dungeons.runs, run)
    return run
end

local function selectRun(run)
    for _, other in ipairs(dungeons.runs) do
        if other.map == run.map then other.selected = other == run or nil end
    end
    currentRun = run
end

local function observeUnit(unit)
    if not currentRun or confirmedCopy then return end
    local guid = UnitGUID(unit)
    if (canaccessvalue and not canaccessvalue(guid)) or type(guid) ~= "string" then return end
    local kind, server, map, zone = guid:match("^(%a+)%-0%-(%d+)%-(%d+)%-(%d+)%-")
    if (kind ~= "Creature" and kind ~= "Vehicle") or tonumber(map) ~= currentRun.map then return end
    local copy = server .. "-" .. zone
    if currentRun.copy ~= copy then
        local match
        for _, run in ipairs(dungeons.runs) do
            if run.map == currentRun.map and run.copy == copy and not run.closed then match = run end
        end
        if match and not currentRun.copy then
            for i, run in ipairs(dungeons.runs) do
                if run == currentRun then table.remove(dungeons.runs, i); break end
            end
        end
        if match or currentRun.copy then selectRun(match or newRun(currentRun.map, currentRun.name)) end
    end
    currentRun.copy = copy
    confirmedCopy = true
    events:UnregisterEvent("NAME_PLATE_UNIT_ADDED")
    events:UnregisterEvent("PLAYER_TARGET_CHANGED")
end

local function enterWorld()
    if not dungeons then return end
    local name, kind, _, _, _, _, _, map = GetInstanceInfo()
    if kind ~= "party" or not map or map <= 0 or not name or name == "" then
        currentRun, confirmedCopy = nil, nil
        events:UnregisterEvent("NAME_PLATE_UNIT_ADDED")
        events:UnregisterEvent("PLAYER_TARGET_CHANGED")
        return
    end
    prune(time())
    dungeons.map, dungeons.name = map, name
    currentRun, confirmedCopy = nil, nil
    for i = #dungeons.runs, 1, -1 do
        local run = dungeons.runs[i]
        if run.map == map and run.selected and not run.closed then currentRun = run; break end
    end
    selectRun(currentRun or newRun(map, name))
    events:RegisterEvent("NAME_PLATE_UNIT_ADDED")
    events:RegisterEvent("PLAYER_TARGET_CHANGED")
    observeUnit("target")
end

function farm.InitDungeons(db)
    db.dungeons = db.dungeons or {runs = {}}
    dungeons = db.dungeons
    prune(time())
    enterWorld()
end

function farm.DungeonReset(name)
    if not dungeons or not name then return end
    for i = #dungeons.runs, 1, -1 do
        local run = dungeons.runs[i]
        if run.name == name and run.selected then
            run.closed = true
            return
        end
    end
end

function farm.DungeonStatus()
    local now = time()
    prune(now)
    local times = {}
    for _, run in ipairs(dungeons.runs) do
        if run.map == dungeons.map and now - run.at < 3600 then times[#times + 1] = run.at end
    end
    local remaining = math.max(0, 5 - #times)
    local nextSlot = times[math.max(1, #times - 4)]
    return #dungeons.runs, remaining, nextSlot and math.max(0, nextSlot + 3600 - now) or 0, dungeons.name
end

for _, event in ipairs({"PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "PLAYER_REGEN_DISABLED",
    "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA"}) do
    events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event, unit)
    if not session then return end
    if event == "ZONE_CHANGED_NEW_AREA" and currentRun then
        local _, kind, _, _, _, _, _, map = GetInstanceInfo()
        if kind ~= "party" or map ~= currentRun.map then enterWorld() end
    elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        enterWorld()
    elseif event == "NAME_PLATE_UNIT_ADDED" or event == "PLAYER_TARGET_CHANGED" then
        observeUnit(unit or "target")
    elseif event == "PLAYER_REGEN_DISABLED" then
        farm.SampleXP()
        pullXP, pullEnded = session.active and 0 or nil, nil
    elseif event == "PLAYER_REGEN_ENABLED" then
        farm.SampleXP()
        if pullXP then session.lastPullXP, pullEnded = pullXP, GetTime() end
    elseif event == "PLAYER_LEVEL_UP" then
        C_Timer.After(0, function()
            farm.SampleXP()
            farm.RefreshProgressLayout()
        end)
    elseif unit == "player" then
        farm.SampleXP()
    end
end)
