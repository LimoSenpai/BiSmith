-- The button on the character window: a tab below it, or one on its right side.
-- It looks like the window it sits on: EllesmereUI's character window, or the game's.
local _, ns = ...

local button -- The one that is shown
local made = {} -- By look and place, so that each is made once
local Place

-- EllesmereUI has its own character window only if that part of it is turned on.
-- Having EllesmereUI installed says nothing about it.
local function IsThemed()
    return EUI_CharSheet_StatsPanel ~= nil or EUI_CharSheet_CalcTab ~= nil
end

-- A dark box with a thin edge, as on EllesmereUI's character window
local function Flat(frame)
    local edge = frame:CreateTexture(nil, 'BACKGROUND', nil, -2)
    edge:SetColorTexture(1, 1, 1, 0.12)
    edge:SetAllPoints()
    local fill = frame:CreateTexture(nil, 'BACKGROUND', nil, -1)
    fill:SetColorTexture(0.05, 0.05, 0.06, 0.96)
    fill:SetPoint('TOPLEFT', 1, -1)
    fill:SetPoint('BOTTOMRIGHT', -1, 1)
    local hover = frame:CreateTexture(nil, 'HIGHLIGHT')
    hover:SetColorTexture(1, 1, 1, 0.08)
    hover:SetAllPoints()
end

local function Make(themed, place)
    local frame
    if place == 'tab' and not themed then
        frame = CreateFrame('Button', 'BiSmithCharacterTab', CharacterFrame, 'PanelTabButtonTemplate')
        frame:SetText('BiSmith')
        PanelTemplates_TabResize(frame, 0)
        PanelTemplates_DeselectTab(frame)
    else
        frame = CreateFrame('Button', nil, CharacterFrame)
        if themed then
            Flat(frame)
        else
            local art = frame:CreateTexture(nil, 'BACKGROUND')
            art:SetTexture('Interface\\SpellBook\\SpellBook-SkillLineTab')
            art:SetSize(64, 64)
            art:SetPoint('TOPLEFT', -3, 11)
            frame:SetHighlightTexture('Interface\\Buttons\\ButtonHilight-Square', 'ADD')
        end
        if place == 'tab' then
            local text = frame:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightSmall')
            text:SetPoint('CENTER')
            text:SetText('BiSmith')
        else
            frame:SetSize(32, 32)
            local icon = frame:CreateTexture(nil, 'ARTWORK')
            icon:SetTexture('Interface\\AddOns\\BiSmith\\icon.tga')
            if themed then
                icon:SetPoint('TOPLEFT', 3, -3)
                icon:SetPoint('BOTTOMRIGHT', -3, 3)
            else
                icon:SetAllPoints()
            end
        end
    end
    frame:SetFrameLevel(CharacterFrame:GetFrameLevel() + 5)
    frame:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
    frame:SetScript('OnClick', function(_, mouseButton)
        GameTooltip:Hide()
        if mouseButton == 'RightButton' then
            ns.ToggleOptions()
        else
            ns.Toggle()
        end
    end)
    frame:SetScript('OnEnter', function(self)
        GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
        GameTooltip:SetText('BiSmith', 1, 1, 1)
        GameTooltip:AddLine('Click: open or close the window')
        GameTooltip:AddLine('Right-click: open or close the options')
        GameTooltip:Show()
    end)
    frame:SetScript('OnLeave', GameTooltip_Hide)
    frame:Hide()
    return frame
end

-- EllesmereUI puts its Upgrades button at the bottom right, and opens its upgrade
-- calculator on the right side. BiSmith stays clear of both.
local watched = {}
local function Watch(frame, script)
    if frame and not watched[frame] then
        watched[frame] = true
        frame:HookScript(script, function()
            C_Timer.After(0, Place)
        end)
        if script == 'OnShow' then
            frame:HookScript('OnHide', function()
                C_Timer.After(0, Place)
            end)
        end
    end
end

function Place()
    local themed, where = IsThemed(), ns.db.characterButton
    if button then
        button:Hide()
        button = nil
    end
    if where == 'off' then
        return
    end
    local look = (themed and 'themed ' or 'game ') .. where
    made[look] = made[look] or Make(themed, where)
    button = made[look]
    button:ClearAllPoints()
    local upgrades, calculator = EUI_CharSheet_CalcTab, EUIUpgCalcFrame
    Watch(upgrades, 'OnClick')
    Watch(calculator, 'OnShow')
    if where == 'side' then
        local beside = CharacterFrame
        if calculator and calculator:IsShown() and calculator:GetLeft() and CharacterFrame:GetRight()
            and calculator:GetLeft() >= CharacterFrame:GetRight() - 5 then
            beside = calculator
        end
        button:SetPoint('TOPLEFT', beside, 'TOPRIGHT', themed and 2 or 0, themed and -40 or -60)
    elseif themed then
        local tab = CharacterFrameTab1
        button:SetSize(tab and tab:GetWidth() or 80, tab and tab:GetHeight() or 30)
        if upgrades and upgrades:IsShown() then
            button:SetPoint('RIGHT', upgrades, 'LEFT', -4, 0)
        else
            button:SetPoint('BOTTOMRIGHT', CharacterFrame, 'BOTTOMRIGHT', -10, -30)
        end
    else
        button:SetPoint('TOPRIGHT', CharacterFrame, 'BOTTOMRIGHT', -10, 2)
    end
    button:Show()
end

function ns.UpdateCharacterButton()
    if CharacterFrame and CharacterFrame:IsShown() then
        Place()
    end
end

function ns.CreateCharacterButton()
    if not CharacterFrame then
        return
    end
    -- A moment later, when EllesmereUI has built its own window
    CharacterFrame:HookScript('OnShow', function()
        Place()
        C_Timer.After(0, Place)
    end)
    ns.UpdateCharacterButton()
end
