local addonName, addon = ...

local function UsesSquareEdge(x, y)
    local shape = GetMinimapShape and GetMinimapShape() or "ROUND"
    local vertical = y < 0 and "BOTTOM" or "TOP"
    local horizontal = x < 0 and "LEFT" or "RIGHT"
    if shape == "SQUARE" then return true end
    if shape:match("^SIDE%-") then
        return shape ~= "SIDE-" .. vertical and shape ~= "SIDE-" .. horizontal
    end
    if shape:match("^CORNER%-") then return shape ~= "CORNER-" .. vertical .. horizontal end
    if shape:match("^TRICORNER%-") then
        local oppositeVertical = y < 0 and "TOP" or "BOTTOM"
        local oppositeHorizontal = x < 0 and "RIGHT" or "LEFT"
        return shape == "TRICORNER-" .. oppositeVertical .. oppositeHorizontal
    end
    return false
end

local function CreateLauncher(title, texture, defaultAngle, settings, open)
    if not Minimap then return end
    local button = CreateFrame("Button", addonName .. "MinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameLevel(Minimap:GetFrameLevel() + 8)
    button:SetHighlightTexture(136477)
    button:RegisterForClicks("LeftButtonUp")
    button:RegisterForDrag("RightButton")

    local background = button:CreateTexture(nil, "BACKGROUND")
    background:SetTexture(136467)
    background:SetSize(22, 22)
    background:SetPoint("CENTER")
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(texture)
    icon:SetSize(18, 18)
    icon:SetPoint("CENTER")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetTexture(136430)
    border:SetSize(50, 50)
    border:SetPoint("TOPLEFT")

    local function Position()
        if button:GetParent() ~= Minimap then return end
        local angle = math.rad(tonumber(settings.minimapAngle) or defaultAngle)
        local x, y = math.cos(angle), math.sin(angle)
        if UsesSquareEdge(x, y) then
            local edge = math.max(math.abs(x), math.abs(y))
            x, y = x / edge, y / edge
        end
        local radiusX, radiusY = Minimap:GetWidth() / 2 + 3, Minimap:GetHeight() / 2 + 3
        button:SetPoint("CENTER", Minimap, "CENTER", x * radiusX, y * radiusY)
    end

    button:SetScript("OnClick", function() open("") end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(title)
        local help = self:GetParent() == Minimap and "Left-click to open. Right-drag to move." or "Left-click to open."
        GameTooltip:AddLine(help, 1, 1, 1)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function(self)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    button:SetScript("OnDragStart", function(self)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        self:SetScript("OnUpdate", function()
            local centerX, centerY = Minimap:GetCenter()
            if not centerX then return end
            local x, y = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            settings.minimapAngle = math.deg(math.atan2(y / scale - centerY, x / scale - centerX))
            Position()
        end)
    end)
    local function StopDrag(self)
        self:SetScript("OnUpdate", nil)
    end
    button:SetScript("OnDragStop", StopDrag)
    button:SetScript("OnHide", StopDrag)
    button:SetScript("OnShow", Position)
    Minimap:HookScript("OnSizeChanged", Position)
    Position()
end

function addon.RegisterMinimapLauncher(title, texture, angle, settingsName, open, available)
    local login = CreateFrame("Frame")
    login:RegisterEvent("PLAYER_LOGIN")
    login:SetScript("OnEvent", function(self)
        self:UnregisterEvent("PLAYER_LOGIN")
        if available and not available() then return end
        _G[settingsName] = _G[settingsName] or {}
        CreateLauncher(title, texture, angle, _G[settingsName], open)
    end)
end
