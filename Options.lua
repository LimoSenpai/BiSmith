-- The options, in a small window of their own.
local _, ns = ...

local UI = ns.UI
local options -- Made when it is first opened

-- An on/off switch: gray, or in the accent color when it is on
local function Switch(parent, IsOn, SetOn)
    local switch = CreateFrame('Button', nil, parent)
    switch:SetSize(32, 16)
    local track = switch:CreateTexture(nil, 'ARTWORK')
    track:SetTexture(ns.MEDIA .. 'switch-track.png')
    track:SetAllPoints()
    local knob = switch:CreateTexture(nil, 'OVERLAY')
    knob:SetTexture(ns.MEDIA .. 'switch-knob.png')
    knob:SetSize(12, 12)
    switch.track = track

    local function Paint()
        knob:ClearAllPoints()
        if IsOn() then
            knob:SetPoint('RIGHT', -2, 0)
            track:SetVertexColor(ns.Accent())
        else
            knob:SetPoint('LEFT', 2, 0)
            track:SetVertexColor(0.35, 0.35, 0.35)
        end
    end
    switch:SetScript('OnClick', function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        SetOn(not IsOn())
        Paint()
    end)
    switch:SetScript('OnShow', Paint)
    ns.WithAccent(Paint)
    return switch
end

local function Build()
    options = UI.Window('BiSmithOptions', 'BiSmith options', 'DIALOG')
    options:SetSize(340, 112)
    options:SetPoint('CENTER')
    local pane = UI.Pane(options)
    pane:SetPoint('TOPLEFT', 8, -34)
    pane:SetPoint('BOTTOMRIGHT', -8, 10)

    local row = CreateFrame('Frame', nil, pane)
    row:SetPoint('TOPLEFT', 1, -18)
    row:SetPoint('RIGHT', -1, 0)
    row:SetHeight(32)
    row:EnableMouse(true)
    local name = UI.Text(row)
    name:SetPoint('LEFT', 10, 0)
    name:SetText('Show a minimap button')
    UI.Tooltip(row, 'Show a minimap button', 'A button at the edge of the minimap that opens BiSmith. Drag it to move it.')

    options.minimap = Switch(row, function()
        return ns.db.minimap.shown
    end, function(on)
        ns.db.minimap.shown = on
        ns.UpdateMinimapButton()
    end)
    options.minimap:SetPoint('RIGHT', -10, 0)
end

function ns.ToggleOptions()
    if options then
        options:SetShown(not options:IsShown())
    else
        Build()
    end
    if options:IsShown() then
        options:Raise()
    end
end
