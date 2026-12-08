local ADDON_NAME, ButtonPerfect = ...

-- Локальные ссылки на стандартное API 3.3.5
local GetActionInfo = GetActionInfo
local GetSpellInfo = GetSpellInfo
local GetSpellName = GetSpellName
local ActionButton_GetPagedID = ActionButton_GetPagedID
local hooksecurefunc = hooksecurefunc
local strtrim = strtrim

-- Состояние аддона
ButtonPerfect.activeSpellName = nil
ButtonPerfect.activeOwnerFrame = nil
ButtonPerfect.isGreeted = false

-- Надежное получение имени заклинания из слота панели действий (учитывает скиллы, таланты и профессии)
function ButtonPerfect.GetActionSpellName(slot)
    if not slot or slot <= 0 then return nil end
    local actionType, id, subType = GetActionInfo(slot)
    if actionType == "spell" and id and id > 0 then
        -- В 3.3.5 id может быть как SpellID, так и индексом в книге заклинаний
        local nameById = GetSpellInfo(id)
        if nameById and ButtonPerfectDB and ButtonPerfectDB[nameById] then
            return nameById
        end
        if subType and GetSpellName then
            local nameByBook = GetSpellName(id, subType)
            if nameByBook then
                return nameByBook
            end
        end
        return nameById
    end
    return nil
end

-- ============================================================================
-- 1. ОБНОВЛЕНИЕ КНОПОК НА ПАНЕЛЯХ
-- ============================================================================
function ButtonPerfect.UpdateSingleButton(button)
    if not button then return end

    -- В стандартном интерфейсе 3.3.5 слот кнопки вычисляется через ActionButton_GetPagedID
    local action = (ActionButton_GetPagedID and ActionButton_GetPagedID(button))
        or button.action
        or (button.GetAttribute and button:GetAttribute("action"))
    if not action or action <= 0 then return end

    local btnName = button:GetName()
    local nameText = button.Name or (btnName and _G[btnName .. "Name"])
    if not nameText then return end

    local actionType = GetActionInfo(action)
    if actionType == "spell" then
        local spellName = ButtonPerfect.GetActionSpellName(action)
        local customLabel = spellName and ButtonPerfectDB and ButtonPerfectDB[spellName]
        if customLabel and customLabel ~= "" then
            nameText:SetText(customLabel)
            nameText:Show()
        else
            nameText:SetText("")
        end
    end
end

function ButtonPerfect.RefreshAllButtons()
    local frame = EnumerateFrames()
    while frame do
        local btnName = frame:GetName()
        if (frame.action or (btnName and _G[btnName .. "Name"])) and frame.GetObjectType and frame:GetObjectType() == "CheckButton" then
            ButtonPerfect.UpdateSingleButton(frame)
        end
        frame = EnumerateFrames(frame)
    end
end

-- ============================================================================
-- 2. ЭЛЕМЕНТЫ УПРАВЛЕНИЯ В КНИГЕ ЗАКЛИНАНИЙ И ТАЛАНТАХ
-- ============================================================================
local bpToggleBtn = CreateFrame("Button", nil, UIParent)
bpToggleBtn:SetSize(15, 15)
bpToggleBtn:SetFrameStrata("DIALOG")
bpToggleBtn:SetFrameLevel(20)
bpToggleBtn:Hide()

bpToggleBtn:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    edgeSize = 1,
})
bpToggleBtn:SetBackdropColor(0.53, 0.85, 0.63, 1) -- Пастельный зеленый
bpToggleBtn:SetBackdropBorderColor(0, 0, 0, 1)    -- Черная рамка

local bpToggleIcon = bpToggleBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
bpToggleIcon:SetPoint("CENTER", 0, 0)
bpToggleIcon:SetText("+")
bpToggleIcon:SetTextColor(0, 0, 0, 1)

-- Тултип самой зеленой кнопки
bpToggleBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("Нажми, чтобы добавить название", 0.96, 0.87, 0.70)
    GameTooltip:Show()
end)

bpToggleBtn:SetScript("OnLeave", function()
    GameTooltip:Hide()
end)

local bpEditBox = CreateFrame("EditBox", nil, UIParent)
bpEditBox:SetSize(105, 20)
bpEditBox:SetFrameStrata("DIALOG")
bpEditBox:SetFrameLevel(25)
bpEditBox:SetAutoFocus(false)
bpEditBox:SetFontObject("GameFontHighlightSmall")
bpEditBox:SetTextInsets(4, 4, 0, 0)
bpEditBox:Hide()

bpEditBox:SetBackdrop({
    bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    edgeSize = 1,
})
bpEditBox:SetBackdropColor(0.08, 0.12, 0.10, 0.95)
bpEditBox:SetBackdropBorderColor(0, 0, 0, 1)

bpEditBox:SetScript("OnEnterPressed", function(self)
    local spellName = ButtonPerfect.activeSpellName
    if spellName and ButtonPerfectDB then
        local text = strtrim(self:GetText() or "")
        if text == "" then
            ButtonPerfectDB[spellName] = nil
        else
            ButtonPerfectDB[spellName] = text
        end
        ButtonPerfect.RefreshAllButtons()
    end
    self:ClearFocus()
    self:Hide()
end)

bpEditBox:SetScript("OnEscapePressed", function(self)
    self:ClearFocus()
    self:Hide()
end)

bpEditBox:SetScript("OnEditFocusLost", function(self)
    self:Hide()
end)

bpToggleBtn:SetScript("OnClick", function(self)
    local spellName = ButtonPerfect.activeSpellName
    if not spellName then return end
    GameTooltip:Hide()
    self:Hide()
    bpEditBox:ClearAllPoints()
    bpEditBox:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 2)
    bpEditBox:SetText((ButtonPerfectDB and ButtonPerfectDB[spellName]) or "")
    bpEditBox:Show()
    bpEditBox:SetFocus()
    bpEditBox:HighlightText()
end)

function ButtonPerfect.AttachToOwner(owner, spellName)
    if not owner or not spellName or bpEditBox:IsShown() then return end
    local ownerName = owner:GetName() or ""

    local isSpellBook = ownerName:match("^SpellButton%d+$")
    local isTalent = ownerName:match("^PlayerTalentFrameTalent%d+$")

    if not isSpellBook and not isTalent then return end

    ButtonPerfect.activeSpellName = spellName
    ButtonPerfect.activeOwnerFrame = owner
    bpToggleBtn:ClearAllPoints()

    if isSpellBook then
        bpToggleBtn:SetPoint("TOPLEFT", owner, "TOPRIGHT", 4, 0)
    else
        bpToggleBtn:SetPoint("TOPLEFT", owner, "TOPRIGHT", 2, 0)
    end

    bpToggleBtn:Show()
end

function ButtonPerfect.HideControls()
    bpToggleBtn:Hide()
    if bpEditBox:IsShown() then
        bpEditBox:ClearFocus()
        bpEditBox:Hide()
    end
    ButtonPerfect.activeSpellName = nil
    ButtonPerfect.activeOwnerFrame = nil
end
local bpCheckFrame = CreateFrame("Frame")
bpCheckFrame:SetScript("OnUpdate", function()
    if not bpToggleBtn:IsShown() or bpEditBox:IsShown() then return end
    local owner = ButtonPerfect.activeOwnerFrame
    if not owner or not owner:IsVisible() or (not MouseIsOver(owner) and not MouseIsOver(bpToggleBtn)) then
        ButtonPerfect.HideControls()
    end
end)


-- ============================================================================
-- 3. ОБРАБОТКА ПОДСКАЗОК (ТУЛТИПОВ)
-- ============================================================================
function ButtonPerfect.InjectTooltip(tooltip, spellName)
    if not spellName or not ButtonPerfectDB then return end
    local customLabel = ButtonPerfectDB[spellName]
    if not customLabel or customLabel == "" then return end

    local left1 = _G[tooltip:GetName() .. "TextLeft1"]
    local right1 = _G[tooltip:GetName() .. "TextRight1"]
    if not left1 then return end

    local origLeft = left1:GetText()
    if not origLeft or origLeft:find(customLabel, 1, true) then return end

    local origRight = right1 and right1:IsShown() and right1:GetText()

    local lines = {}
    for i = 2, tooltip:NumLines() do
        local l = _G[tooltip:GetName() .. "TextLeft" .. i]
        local r = _G[tooltip:GetName() .. "TextRight" .. i]
        lines[#lines + 1] = {
            lt = l and l:GetText() or "",
            lr = l and { l:GetTextColor() } or { 1, 1, 1 },
            rt = (r and r:IsShown()) and r:GetText() or nil,
            rr = r and { r:GetTextColor() } or { 1, 1, 1 },
        }
    end

    tooltip:ClearLines()
    tooltip:AddLine(customLabel, 0.96, 0.87, 0.70) -- Бежевый заголовок
    if origRight and origRight ~= "" then
        tooltip:AddDoubleLine(origLeft, origRight, 1, 1, 1, 0.5, 0.5, 0.5)
    else
        tooltip:AddLine(origLeft, 1, 1, 1)
    end

    for _, line in ipairs(lines) do
        if line.rt then
            tooltip:AddDoubleLine(line.lt, line.rt, line.lr[1], line.lr[2], line.lr[3], line.rr[1], line.rr[2], line.rr[3])
        else
            tooltip:AddLine(line.lt, line.lr[1], line.lr[2], line.lr[3], true)
        end
    end

    tooltip:Show()
end

-- ============================================================================
-- 4. БЕЗОПАСНЫЕ ХУКИ И ИНИЦИАЛИЗАЦИЯ
-- ============================================================================
hooksecurefunc(GameTooltip, "SetAction", function(self, slot)
    local spellName = self:GetSpell() or ButtonPerfect.GetActionSpellName(slot)
    if spellName then
        ButtonPerfect.InjectTooltip(self, spellName)
    end
end)

hooksecurefunc(GameTooltip, "SetSpell", function(self)
    local spellName = self:GetSpell()
    if spellName then
        ButtonPerfect.AttachToOwner(self:GetOwner(), spellName)
        ButtonPerfect.InjectTooltip(self, spellName)
    end
end)

hooksecurefunc(GameTooltip, "SetTalent", function(self)
    local spellName = self:GetSpell()
    if spellName then
        ButtonPerfect.AttachToOwner(self:GetOwner(), spellName)
        ButtonPerfect.InjectTooltip(self, spellName)
    end
end)

if ActionButton_Update then
    hooksecurefunc("ActionButton_Update", ButtonPerfect.UpdateSingleButton)
end

local bpEventFrame = CreateFrame("Frame")
bpEventFrame:RegisterEvent("ADDON_LOADED")
bpEventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
bpEventFrame:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
bpEventFrame:RegisterEvent("ACTIONBAR_PAGE_CHANGED")
bpEventFrame:RegisterEvent("UPDATE_BONUS_ACTIONBAR")

bpEventFrame:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == ADDON_NAME then
            ButtonPerfectDB = ButtonPerfectDB or {}
            if SpellBookFrame then
                SpellBookFrame:HookScript("OnHide", ButtonPerfect.HideControls)
            end
        elseif arg1 == "Blizzard_TalentUI" then
            if PlayerTalentFrame then
            PlayerTalentFrame:HookScript("OnHide", ButtonPerfect.HideControls)
        end
    end
elseif event == "PLAYER_ENTERING_WORLD" then
    if not ButtonPerfect.isGreeted then
        DEFAULT_CHAT_FRAME:AddMessage("Button Perfect - теперь ты знаешь где что", 0.96, 0.87, 0.70)
        ButtonPerfect.isGreeted = true
    end
    ButtonPerfect.RefreshAllButtons()
else
    ButtonPerfect.RefreshAllButtons()
end
end)
