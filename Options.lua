-- The options, in a small window of their own.
local _, ns = ...

local UI = ns.UI
local ROW_HEIGHT = 32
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

-- One line for each option: the name, what it does, and the switch
local function Row(pane, index, title, text, IsOn, SetOn)
    local row = CreateFrame('Frame', nil, pane)
    row:SetPoint('TOPLEFT', 1, -18 - (index - 1) * ROW_HEIGHT)
    row:SetPoint('RIGHT', -1, 0)
    row:SetHeight(ROW_HEIGHT)
    row:EnableMouse(true)
    local name = UI.Text(row)
    name:SetPoint('LEFT', 10, 0)
    name:SetText(title)
    UI.Tooltip(row, title, text)
    local switch = Switch(row, IsOn, SetOn)
    switch:SetPoint('RIGHT', -10, 0)
    return switch
end

local function Build()
    options = UI.Window('BiSmithOptions', 'BiSmith options', 'DIALOG')
    options:SetSize(340, 80 + 3 * ROW_HEIGHT)
    options:SetPoint('CENTER')
    local pane = UI.Pane(options)
    pane:SetPoint('TOPLEFT', 8, -34)
    pane:SetPoint('BOTTOMRIGHT', -8, 10)

    options.minimap = Row(pane, 1, 'Show a minimap button',
        'A button at the edge of the minimap that opens BiSmith. Drag it to move it.',
        function()
            return ns.db.minimap.shown
        end, function(on)
            ns.db.minimap.shown = on
            ns.UpdateMinimapButton()
        end)
    options.tooltipLine = Row(pane, 2, 'Show "BiS for you" in tooltips',
        'Marks items from your list wherever you see them: bags, loot, links, vendors and the Adventure Guide.',
        function()
            return ns.db.tooltipLine
        end, function(on)
            ns.db.tooltipLine = on
        end)
    options.dropAlerts = Row(pane, 3, 'Alert me when a BiS item drops',
        'A message and a sound when you can roll for an item from your list, or when you get one.',
        function()
            return ns.db.dropAlerts
        end, function(on)
            ns.db.dropAlerts = on
            ns.UpdateDropAlerts()
        end)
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
