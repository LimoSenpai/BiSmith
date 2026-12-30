-- The options, in a small window of their own.
local _, ns = ...

local UI = ns.UI
local ROW_HEIGHT = 32
local options, question -- Made when they are first opened

-- A white knob hardly shows on a very light class color (Priest, Rogue)
local function IsLightClass()
    local _, class = UnitClass('player')
    local r, g, b = C_ClassColor.GetClassColor(class):GetRGB()
    return 0.2126 * r + 0.7152 * g + 0.0722 * b > 0.85
end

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
    switch.track, switch.knob = track, knob

    local function Paint()
        knob:ClearAllPoints()
        local shade = IsOn() and IsLightClass() and 0.15 or 1
        knob:SetVertexColor(shade, shade, shade)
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

-- Asks for a reload if the look needs one. Going back to the look you have takes the question away.
local function AskReload()
    if not ns.LookNeedsReload() then
        if question then
            question:Hide()
        end
        return
    end
    if not question then
        question = UI.Window('BiSmithReload', 'BiSmith', 'FULLSCREEN_DIALOG')
        question:SetSize(300, 110)
        question:SetPoint('CENTER')
        local text = UI.Text(question, nil, 'CENTER')
        text:SetPoint('TOP', 0, -42)
        text:SetText('The new look needs a reload.')
        question.accept = UI.Button(question, 'Reload now', 110, function()
            ReloadUI()
        end)
        question.accept:SetPoint('BOTTOMRIGHT', question, 'BOTTOM', -4, 14)
        question.later = UI.Button(question, 'Later', 110, function()
            question:Hide()
        end)
        question.later:SetPoint('BOTTOMLEFT', question, 'BOTTOM', 4, 14)
    end
    question:Show()
    question:Raise()
end

local PLACES = {
    { key = 'tab', label = 'Bottom tab' },
    { key = 'side', label = 'Side tab' },
    { key = 'off', label = 'Off' },
}

local function PlaceLabel()
    for _, place in ipairs(PLACES) do
        if place.key == ns.db.characterButton then
            return place.label
        end
    end
    return PLACES[1].label
end

-- A row with a button that opens the list of places
local function PlaceRow(pane, index)
    local row = CreateFrame('Frame', nil, pane)
    row:SetPoint('TOPLEFT', 1, -18 - (index - 1) * ROW_HEIGHT)
    row:SetPoint('RIGHT', -1, 0)
    row:SetHeight(ROW_HEIGHT)
    row:EnableMouse(true)
    local name = UI.Text(row)
    name:SetPoint('LEFT', 10, 0)
    name:SetText('Button on the character window')
    UI.Tooltip(row, 'Button on the character window', 'Where the button that opens BiSmith sits.')
    local button
    button = UI.Button(row, PlaceLabel(), 100, function(self)
        MenuUtil.CreateContextMenu(self, function(_, menu)
            for _, place in ipairs(PLACES) do
                menu:CreateRadio(place.label, function()
                    return ns.db.characterButton == place.key
                end, function()
                    ns.db.characterButton = place.key
                    button:SetText(place.label)
                    ns.UpdateCharacterButton()
                    return MenuResponse.CloseAll
                end)
            end
        end)
    end)
    button:SetPoint('RIGHT', -10, 0)
    return button
end

local function Build()
    options = UI.Window('BiSmithOptions', 'BiSmith options', 'DIALOG')
    options:SetSize(340, 80 + (ns.hasEllesmereUI and 6 or 5) * ROW_HEIGHT)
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
    options.vaultMarks = Row(pane, 4, 'Mark BiS items in the Great Vault',
        'A "BiS" mark on the rewards that are on your list, or a tick if you have a copy that is as good.',
        function()
            return ns.db.vaultMarks
        end, function(on)
            ns.db.vaultMarks = on
            ns.UpdateVaultMarks()
        end)
    options.characterButton = PlaceRow(pane, 5)
    if not ns.hasEllesmereUI then
        return
    end

    options.matchEllesmereUI = Row(pane, 6, 'Match EllesmereUI',
        "Turn this off for the game's standard look. EllesmereUI has a switch for BiSmith too, and both have to be on. Needs a reload.",
        function()
            return ns.db.matchEllesmereUI
        end, function(on)
            ns.db.matchEllesmereUI = on
            AskReload()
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
