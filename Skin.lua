-- The look. With EllesmereUI (EUI), its public skinning API (SKINNING_API.md)
-- paints the window, and the accent follows EUI's. Without it, or with the skin
-- turned off in EUI's options or in ours, the window keeps the game's standard look
-- and the accent is the color of your class.
local _, ns = ...

local MEDIA = 'Interface\\AddOns\\BiSmith\\Media\\'
ns.MEDIA = MEDIA

ns.COLORS = {
    missing = { 1, 0.76, 0.28 },
    enchant = { 0.56, 0.82, 0.96 },
    gem = { 0.83, 0.85, 0.86 },
    gray = { 0.65, 0.65, 0.65 },
    dim = { 0.5, 0.5, 0.5 },
    white = { 1, 1, 1 },
    error = { 1, 0.35, 0.3 },
}
local GLOW_TOP, GLOW_CORNER, GLOW_SIZE = 0.12, 0.22, 200
local TITLE_HEIGHT = 25

local offered = nil -- EUI's functions, once it hands them to us
local S = nil -- The same, once we use them
local wanted = nil -- The option, as it was when the settings were loaded
local painters = {} -- Run now, and again when the accent changes
local parts = { text = {}, buttons = {}, panes = {}, windows = {}, scrollBars = {}, boxes = {}, tabs = {}, sideTabs = {}, closes = {} }
local paint = {}

function ns.Accent()
    if S then
        return S.GetAccentColor()
    end
    -- Only the class name: UnitClass also returns a number, and GetClassColor fails on it
    local _, class = UnitClass('player')
    return C_ClassColor.GetClassColor(class):GetRGB()
end

-- Whether EllesmereUI's look is on
function ns.IsSkinned()
    return S ~= nil
end

function ns.WithAccent(painter)
    table.insert(painters, painter)
    painter(ns.Accent())
end

local function PaintAccents()
    for _, painter in ipairs(painters) do
        painter(ns.Accent())
    end
end

-- EUI keeps clearing the art on frames it has painted, so ours sits on its own frame.
local function Layer(parent)
    local layer = CreateFrame('Frame', nil, parent)
    layer:SetFrameLevel(parent:GetFrameLevel())
    layer:SetAllPoints(parent)
    return layer
end

local function Backdrop(frame)
    local layer = Layer(frame)
    local stone = layer:CreateTexture(nil, 'BACKGROUND', nil, -5)
    stone:SetTexture(MEDIA .. 'stone.png', 'REPEAT', 'REPEAT')
    stone:SetHorizTile(true)
    stone:SetVertTile(true)
    stone:SetPoint('TOPLEFT', 2, -TITLE_HEIGHT)
    stone:SetPoint('BOTTOMRIGHT', -2, 2)

    local top = layer:CreateTexture(nil, 'BACKGROUND', nil, -4)
    top:SetColorTexture(1, 1, 1, 1)
    top:SetPoint('TOPLEFT', stone)
    top:SetPoint('TOPRIGHT', stone)
    top:SetHeight(90)

    local corners = {}
    for i, point in ipairs({ 'BOTTOMLEFT', 'BOTTOMRIGHT' }) do
        local corner = layer:CreateTexture(nil, 'BACKGROUND', nil, -4)
        corner:SetTexture(MEDIA .. 'corner-glow.png')
        corner:SetPoint(point, stone)
        corner:SetSize(GLOW_SIZE, GLOW_SIZE)
        if i == 2 then
            corner:SetTexCoord(1, 0, 0, 1) -- Mirrored
        end
        corners[i] = corner
    end

    local line = layer:CreateTexture(nil, 'BACKGROUND', nil, -3)
    line:SetPoint('TOPLEFT', stone)
    line:SetPoint('TOPRIGHT', stone)
    line:SetHeight(1)

    ns.WithAccent(function(r, g, b)
        top:SetGradient('VERTICAL', CreateColor(r, g, b, 0), CreateColor(r, g, b, GLOW_TOP))
        corners[1]:SetVertexColor(r, g, b, GLOW_CORNER)
        corners[2]:SetVertexColor(r, g, b, GLOW_CORNER)
        line:SetColorTexture(r, g, b, 0.4)
    end)
end

function paint.windows(frame)
    S.Shell(frame)
    Backdrop(frame)
    if frame.NineSlice then
        S.FadeNineSlice(frame.NineSlice)
    end
    if frame.Bg then
        frame.Bg:SetAlpha(0)
    end
    if frame.PortraitContainer then
        frame.PortraitContainer:SetAlpha(0)
    end
    if frame.TitleContainer then
        S.White(frame.TitleContainer.TitleText)
    end
    S.CloseButton(frame.CloseButton)
end

function paint.closes(button)
    S.CloseButton(button)
end

function paint.text(text)
    S.Font(text)
end

-- A font object brings the game's font back, so EUI's has to follow. Set the color after this.
function ns.SetFont(text, font)
    text:SetFontObject(font)
    if S then
        S.Font(text)
    end
end

function paint.buttons(button)
    S.Button(button)
    S.StateButtonLabel(button)
end

function paint.panes(pane)
    S.Inset(pane)
    local border = Layer(pane)
    S.Panel(border, { noBg = true })
end

function paint.scrollBars(bar)
    S.ScrollBar(bar)
end

function paint.boxes(box)
    S.Panel(box, { inset = true })
end

function paint.tabs(tab)
    S.Tab(tab)
    -- Ours never is the open tab of the character window
    if S.SetTabSelection then
        S.SetTabSelection(tab, false)
    end
end

function paint.sideTabs(button)
    button.art:SetAlpha(0) -- The game's tab shape
    S.Panel(button)
end

-- The window hands its parts over with this, before or after EUI is ready.
function ns.Style(kind, part)
    table.insert(parts[kind], part)
    if S then
        paint[kind](part)
    end
    return part
end

ns.hasEllesmereUI = EllesmereUI ~= nil and EllesmereUI.RegisterSkin ~= nil

-- Puts EUI's look on, once EUI is ready and the settings are loaded, in either order
local function UpdateLook()
    if S or not offered or not wanted then
        return
    end
    S = offered
    for kind, list in pairs(parts) do
        for _, part in ipairs(list) do
            paint[kind](part)
        end
    end
    PaintAccents()
    S.OnLooksChanged(function()
        PaintAccents()
        ns.Refresh()
    end)
    ns.Refresh()
end

function ns.LoadLook()
    wanted = ns.db.matchEllesmereUI
    UpdateLook()
end

-- EUI's paint doesn't come off while the game runs, so a change counts from the next
-- reload, in both directions like in the other LimoUI addons.
function ns.LookNeedsReload()
    return ns.db.matchEllesmereUI ~= wanted
end

if ns.hasEllesmereUI then
    EllesmereUI.RegisterSkin('BiSmith', function(functions)
        offered = functions
        UpdateLook()
    end)
end

-- The "What's new" window that the LimoUI addons share. Whichever addon is first paints
-- it, so this look is the same as theirs.
local painted = setmetatable({}, { __mode = 'k' })

local function Once(frame)
    if not frame or painted[frame] then
        return false
    end
    painted[frame] = true
    return true
end

local function NewsPane(parent)
    local pane = Layer(parent)
    S.Panel(pane, { noBg = true })
    local fill = Layer(pane):CreateTexture(nil, 'BACKGROUND', nil, -3)
    fill:SetColorTexture(0, 0, 0, 0.28)
    fill:SetAllPoints()
end

local function NewsButton(button)
    if button then
        paint.buttons(button)
    end
end

-- Called each time the window is laid out. It keeps the standard look without EUI.
function ns.SkinNews(window)
    if not S then
        return
    end
    if Once(window) then
        -- This window names its close button differently
        window.CloseButton = window.CloseButton or window.ClosePanelButton
        paint.windows(window)
    end
    local stage = window.Stage
    if Once(stage) then
        stage.Background:SetAlpha(0)
        S.FadeNineSlice(stage.NineSlice)
        NewsPane(stage)
        ns.WithAccent(function(r, g, b)
            stage.Title:SetTextColor(r, g, b)
        end)
        NewsButton(stage.Back)
        NewsButton(stage.Next)
        NewsButton(window.Older)
        NewsButton(window.Newer)
    end
    -- What is new stays yellow. The same header can be another group in the next release.
    for _, header in ipairs(window.headers) do
        if not header.isNew then
            header:SetTextColor(ns.Accent())
        end
    end
    for _, list in ipairs({ window.rows, window.addonRows }) do
        for _, row in ipairs(list) do
            if Once(row) then
                ns.WithAccent(function(r, g, b)
                    row.Selected:SetColorTexture(r, g, b, 0.15)
                end)
            end
        end
    end
end
