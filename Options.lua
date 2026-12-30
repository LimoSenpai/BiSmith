-- The options. With LimoUI they are a page in its window, without it a small
-- window of their own.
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

local function SetPlace(key)
    ns.db.characterButton = key
    ns.UpdateCharacterButton()
end

local PLACE_NAME = 'Button on the character window'
local PLACE_TEXT = 'Where the button that opens BiSmith sits.'

-- The switches, for both places they are shown in
local MINIMAP = {
    name = 'Show a minimap button',
    tooltip = 'A button at the edge of the minimap that opens BiSmith. Drag it to move it.',
    get = function()
        return ns.db.minimap.shown
    end,
    set = function(on)
        ns.db.minimap.shown = on
        ns.UpdateMinimapButton()
    end,
}
local TOOLTIP_LINE = {
    name = 'Show "BiS for you" in tooltips',
    tooltip = 'Marks items from your list wherever you see them: bags, loot, links, vendors and the Adventure Guide.',
    get = function()
        return ns.db.tooltipLine
    end,
    set = function(on)
        ns.db.tooltipLine = on
    end,
}
local DROP_ALERTS = {
    name = 'Alert me when a BiS item drops',
    tooltip = 'A message and a sound when you can roll for an item from your list, or when you get one.',
    get = function()
        return ns.db.dropAlerts
    end,
    set = function(on)
        ns.db.dropAlerts = on
        ns.UpdateDropAlerts()
    end,
}
local SET_WARNING = {
    name = 'Warn me without the 4-set',
    tooltip = 'A banner and a sound in a city or inn, on entering a dungeon or raid and on ready checks, if you own 4 tier pieces but wear fewer.',
    get = function()
        return ns.db.setWarningOn
    end,
    set = function(on)
        ns.db.setWarningOn = on
        ns.UpdateSetWarning()
    end,
}
local VAULT_MARKS = {
    name = 'Mark BiS items in the Great Vault',
    tooltip = 'A "BiS" mark on the rewards that are on your list, or a tick if you have a copy that is as good.',
    get = function()
        return ns.db.vaultMarks
    end,
    set = function(on)
        ns.db.vaultMarks = on
        ns.UpdateVaultMarks()
    end,
}
local MATCH = {
    name = 'Match EllesmereUI',
    tooltip = "Turn this off for the game's standard look. EllesmereUI has a switch for BiSmith too, and both have to be on. Needs a reload.",
    get = function()
        return ns.db.matchEllesmereUI
    end,
    set = function(on)
        ns.db.matchEllesmereUI = on
    end,
}

local function PageSwitch(option, reload)
    return { type = 'switch', name = option.name, tooltip = option.tooltip, get = option.get, set = option.set, reload = reload }
end

local choices = {}
for _, place in ipairs(PLACES) do
    table.insert(choices, { place.key, place.label })
end

local page = {
    PageSwitch(MINIMAP),
    PageSwitch(TOOLTIP_LINE),
    PageSwitch(DROP_ALERTS),
    PageSwitch(SET_WARNING),
    PageSwitch(VAULT_MARKS),
    { type = 'choice', name = PLACE_NAME, tooltip = PLACE_TEXT, choices = choices, set = SetPlace,
        get = function()
            return ns.db.characterButton
        end },
}
if ns.hasEllesmereUI then
    table.insert(page, PageSwitch(MATCH, true)) -- LimoUI then offers the reload
end
local NEWS_TEXT = 'The release notes.'
table.insert(page, { type = 'button', name = "What's new", tooltip = NEWS_TEXT, text = 'Release notes',
    onClick = function()
        ns.ToggleNews()
    end })

-- LimoUI reads this when it opens the page. It needs nothing from LimoUI itself.
LimoUIPages = LimoUIPages or {}
LimoUIPages.BiSmith = {
    open = function()
        ns.Toggle()
    end,
    groups = { { title = 'Options', options = page } },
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
    name:SetText(PLACE_NAME)
    UI.Tooltip(row, PLACE_NAME, PLACE_TEXT)
    local button
    button = UI.Button(row, PlaceLabel(), 100, function(self)
        MenuUtil.CreateContextMenu(self, function(_, menu)
            for _, place in ipairs(PLACES) do
                menu:CreateRadio(place.label, function()
                    return ns.db.characterButton == place.key
                end, function()
                    SetPlace(place.key)
                    button:SetText(place.label)
                    return MenuResponse.CloseAll
                end)
            end
        end)
    end)
    button:SetPoint('RIGHT', -10, 0)
    return button
end

local function NewsRow(pane, index)
    local row = CreateFrame('Frame', nil, pane)
    row:SetPoint('TOPLEFT', 1, -18 - (index - 1) * ROW_HEIGHT)
    row:SetPoint('RIGHT', -1, 0)
    row:SetHeight(ROW_HEIGHT)
    row:EnableMouse(true)
    local name = UI.Text(row)
    name:SetPoint('LEFT', 10, 0)
    name:SetText("What's new")
    UI.Tooltip(row, "What's new", NEWS_TEXT)
    local button = UI.Button(row, 'Release notes', 100, function()
        ns.ToggleNews()
    end)
    button:SetPoint('RIGHT', -10, 0)
    return button
end

local function Build()
    options = UI.Window('BiSmithOptions', 'BiSmith options', 'DIALOG')
    options:SetSize(340, 80 + (ns.hasEllesmereUI and 8 or 7) * ROW_HEIGHT)
    options:SetPoint('CENTER')
    local pane = UI.Pane(options)
    pane:SetPoint('TOPLEFT', 8, -34)
    pane:SetPoint('BOTTOMRIGHT', -8, 10)

    local function Option(index, option, SetOn)
        return Row(pane, index, option.name, option.tooltip, option.get, SetOn or option.set)
    end
    options.minimap = Option(1, MINIMAP)
    options.tooltipLine = Option(2, TOOLTIP_LINE)
    options.dropAlerts = Option(3, DROP_ALERTS)
    options.setWarning = Option(4, SET_WARNING)
    options.vaultMarks = Option(5, VAULT_MARKS)
    options.characterButton = PlaceRow(pane, 6)
    if ns.hasEllesmereUI then
        options.matchEllesmereUI = Option(7, MATCH, function(on)
            MATCH.set(on)
            AskReload()
        end)
    end
    options.news = NewsRow(pane, ns.hasEllesmereUI and 8 or 7)
end

function ns.ToggleOptions()
    if LimoUI_TogglePage then
        LimoUI_TogglePage('BiSmith')
        return
    end
    if options then
        options:SetShown(not options:IsShown())
    else
        Build()
    end
    if options:IsShown() then
        options:Raise()
    end
end
