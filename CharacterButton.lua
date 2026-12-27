-- A button on the character window that opens BiSmith: a tab below it, or a tab at
-- its right side. EllesmereUI has no API for that window, so both hang on the
-- game's own frame.
local _, ns = ...

local tab, side
local hooked = false

local function Click()
    ns.Toggle()
end

local function ShowTooltip(self)
    GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
    GameTooltip:SetText('BiSmith', 1, 1, 1)
    GameTooltip:AddLine('Your best-in-slot list', nil, nil, nil, true)
    GameTooltip:Show()
end

local function MakeTab()
    local button = CreateFrame('Button', 'BiSmithCharacterTab', CharacterFrame, 'PanelTabButtonTemplate')
    button:SetText('BiSmith')
    PanelTemplates_TabResize(button, 0)
    PanelTemplates_DeselectTab(button)
    button:SetScript('OnClick', Click)
    return ns.Style('tabs', button)
end

local function MakeSide()
    local button = CreateFrame('Button', 'BiSmithCharacterSideTab', CharacterFrame)
    button:SetSize(32, 32)
    button:SetPoint('TOPLEFT', CharacterFrame, 'TOPRIGHT', 0, -40)
    button.art = button:CreateTexture(nil, 'BACKGROUND')
    button.art:SetTexture('Interface\\SpellBook\\SpellBook-SkillLineTab')
    button.art:SetSize(64, 64)
    button.art:SetPoint('TOPLEFT', -3, 11)
    -- On a frame of its own, since EllesmereUI clears the art of what it paints
    local holder = CreateFrame('Frame', nil, button)
    holder:SetAllPoints()
    local icon = holder:CreateTexture(nil, 'ARTWORK')
    icon:SetTexture('Interface\\AddOns\\BiSmith\\icon.tga')
    icon:SetPoint('TOPLEFT', 2, -2)
    icon:SetPoint('BOTTOMRIGHT', -2, 2)
    local hover = holder:CreateTexture(nil, 'HIGHLIGHT')
    hover:SetColorTexture(1, 1, 1, 0.12)
    hover:SetAllPoints()
    button:SetScript('OnClick', Click)
    button:SetScript('OnEnter', ShowTooltip)
    button:SetScript('OnLeave', GameTooltip_Hide)
    return ns.Style('sideTabs', button)
end

-- The bottom right corner, or left of EllesmereUI's "Upgrades" tab when that is there
local function PlaceTab()
    if not tab then
        return
    end
    local upgrades = EUI_CharSheet_CalcTab
    tab:ClearAllPoints()
    if upgrades and upgrades:IsShown() then
        tab:SetPoint('TOPRIGHT', upgrades, 'TOPLEFT', -2, 0)
    else
        tab:SetPoint('TOPRIGHT', CharacterFrame, 'BOTTOMRIGHT', -10, 2)
    end
end

-- ns.db.characterButton: 'tab', 'side' or 'off'
function ns.UpdateCharacterButton()
    if not CharacterFrame then
        return
    end
    local place = ns.db.characterButton
    if place == 'tab' then
        tab = tab or MakeTab()
    elseif place == 'side' then
        side = side or MakeSide()
    end
    if tab then
        tab:SetShown(place == 'tab')
    end
    if side then
        side:SetShown(place == 'side')
    end
    PlaceTab()
    if not hooked then
        hooked = true
        -- EllesmereUI makes its tab while the window opens, so look again right after
        CharacterFrame:HookScript('OnShow', function()
            PlaceTab()
            C_Timer.After(0, PlaceTab)
        end)
    end
end
