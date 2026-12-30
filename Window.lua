-- The window: three views of the same rows, and the "To get" tab.
local _, ns = ...

local COLORS, MEDIA = ns.COLORS, ns.MEDIA
local TOP, SIDE, FOOTER = 63, 8, 32 -- Title and buttons, the left and right edge, the line below
local MAX_ROWS = 16 -- Two weapons
local LINE_ROWS = 15 -- What the heights below are made for

local VIEWS = {
    { key = 'slim', label = 'Slim list', icon = 'view-slim.png', width = 384, height = 636, rowHeight = 25 },
    { key = 'sheet', label = 'Character sheet', icon = 'view-sheet.png', width = 680, height = 585, rowHeight = 58 },
    { key = 'table', label = 'Wide table', icon = 'view-table.png', width = 920, height = 512, rowHeight = 25 },
}

local window -- Made when it is first opened
local rows, picked, tab = {}, 1, 'gear'
local page -- The part of "To get" you picked. nil: the first one with something in it

local function View()
    for _, view in ipairs(VIEWS) do
        if view.key == ns.db.view then
            return view
        end
    end
    return VIEWS[1]
end

-------------------------------------------------------------------------------
-- Small parts
-------------------------------------------------------------------------------

local function Text(parent, font, justify)
    local text = parent:CreateFontString(nil, 'ARTWORK', font or 'GameFontHighlightSmall')
    text:SetJustifyH(justify or 'LEFT')
    text:SetWordWrap(false)
    return ns.Style('text', text)
end

local function Color(text, color)
    text:SetTextColor(color[1], color[2], color[3])
end

local function Button(parent, label, width, onClick)
    local button = CreateFrame('Button', nil, parent, 'UIPanelButtonTemplate')
    button:SetSize(width, 22)
    button:SetText(label)
    button:SetScript('OnClick', onClick)
    return ns.Style('buttons', button)
end

-- A button for a tab. SetChosen shows that it is the open one: in the game's standard look
-- it stays lit like under the mouse and its text is white, with the EllesmereUI look it
-- gets a line in the accent color under it.
local function Tab(parent, label, width, height, onClick)
    local button = Button(parent, label, width, onClick)
    button:SetHeight(height)
    local holder = CreateFrame('Frame', nil, button)
    holder:SetAllPoints()
    button.line = holder:CreateTexture(nil, 'OVERLAY')
    button.line:SetPoint('BOTTOMLEFT', 1, 0)
    button.line:SetPoint('BOTTOMRIGHT', -1, 0)
    button.line:SetHeight(2)

    local lit = false
    local function paint()
        local skinned = ns.IsSkinned()
        button.line:SetShown(button.chosen and skinned)
        local light = button.chosen and not skinned
        -- With EllesmereUI nothing is touched, unless we lit it before its look arrived
        if skinned and not lit then
            return
        end
        lit = light
        button:SetNormalFontObject(light and 'GameFontHighlight' or 'GameFontNormal')
        if light then
            button:LockHighlight()
        else
            button:UnlockHighlight()
        end
    end
    function button:SetChosen(chosen)
        self.chosen = chosen
        paint()
    end
    button.chosen = false
    ns.WithAccent(function(r, g, b)
        button.line:SetColorTexture(r, g, b)
        paint()
    end)
    return button
end

local function Pane(parent)
    local pane = CreateFrame('Frame', nil, parent, 'InsetFrameTemplate')
    local fill = pane:CreateTexture(nil, 'BACKGROUND', nil, 2)
    fill:SetColorTexture(0, 0, 0, 0.28)
    fill:SetAllPoints()
    return ns.Style('panes', pane)
end

local function Tooltip(frame, title, line)
    frame:SetScript('OnEnter', function(self)
        GameTooltip:SetOwner(self, 'ANCHOR_BOTTOMRIGHT')
        GameTooltip:SetText(title, 1, 1, 1)
        if line then
            GameTooltip:AddLine(line, nil, nil, nil, true)
        end
        GameTooltip:Show()
    end)
    frame:SetScript('OnLeave', GameTooltip_Hide)
end

local function NameColor(row)
    if row.unmatched then
        return COLORS.error
    end
    local color = row.quality and ITEM_QUALITY_COLORS[row.quality]
    return color and { color.r, color.g, color.b } or COLORS.white
end

local function PlaceText(row)
    if row.tooLow then
        return ('Owned, too low: %d of %d'):format(row.level, row.target)
    end
    if row.accepted then
        return ('Owned, good enough: %d of %d'):format(row.level, row.target)
    end
    return row.owned and 'Owned' or row.place
end

-- "Missing: x" and so on, and its color
local function ExtraText(extra, color)
    if not extra then
        return '', COLORS.gray
    elseif extra.wornLacks then
        return extra.text .. ' (now: ' .. extra.wornLacks .. ')', COLORS.missing
    elseif extra.state == 'missing' then
        return 'Missing: ' .. extra.text .. (extra.noSocket and ' (needs a socket)' or ''), COLORS.missing
    elseif extra.state == 'other' then
        return extra.text .. ' (now: ' .. (extra.has or 'something else') .. ')', COLORS.gray
    elseif extra.state == 'unsure' then
        return extra.text .. " (can't tell if it is on)", COLORS.gray
    end
    return extra.text, color
end

-- Filled = done, yellow = missing, hollow gray = not owned yet or unsure, hollow accent = something else on it
local function PaintDot(dot, extra)
    dot:SetShown(extra ~= nil)
    if not extra then
        return
    end
    local r, g, b = ns.Accent()
    if extra.state == 'missing' then
        r, g, b = unpack(COLORS.missing)
    elseif extra.state == 'later' or extra.state == 'unsure' then
        r, g, b = unpack(COLORS.dim)
    end
    local filled = extra.state == 'done' or extra.state == 'missing'
    dot:SetTexture(MEDIA .. (filled and 'dot.png' or 'ring.png'))
    dot:SetVertexColor(r, g, b)
    -- Hollow yellow = not owned yet, and what you wear there now has none
    if extra.wornLacks then
        dot:SetVertexColor(unpack(COLORS.missing))
    end
end

-- True if a click on this line only picks it. The next click opens the Adventure Guide.
function ns.PicksFirst(frame)
    return frame.index ~= nil and frame.index ~= picked
end

-------------------------------------------------------------------------------
-- Picking an enchant or gem
-------------------------------------------------------------------------------

local function Radios(menu, row, kind, socket, options)
    local function Add(label, option)
        menu:CreateRadio(label, function()
            local picked = ns.Picked(row, kind, socket)
            return ns.SameOption(picked, option)
        end, function()
            ns.Pick(row, kind, socket, option)
            ns.Refresh()
            return MenuResponse.CloseAll
        end)
    end
    Add("List's pick: " .. (ns.ListPick(row, kind, socket) or 'none'), nil)
    for _, option in ipairs(options) do
        -- A gem's name in your language, once the game knows it
        local label = kind == 'gem' and C_Item.GetItemInfo(option.id) or option.name
        Add(option.onItNow and (label .. ' (on it now)') or label, option)
    end
end

-- The choices of one kind, straight into the menu, or one submenu for each socket
local function PickEntries(menu, row, kind)
    local options = ns.Options(row, kind)
    if kind ~= 'gem' or ns.Sockets(row) < 2 then
        Radios(menu, row, kind, 1, options)
        return
    end
    for socket = 1, ns.Sockets(row) do
        Radios(menu:CreateButton('Socket ' .. socket), row, kind, socket, options)
    end
end

-- On the bonus roll page you tick off what a roll has already given you
local function RollMenu(frame, row, roll)
    MenuUtil.CreateContextMenu(frame, function(_, menu)
        menu:CreateTitle(row.name)
        menu:CreateCheckbox('Already rolled', function()
            return ns.IsRolled(roll.key, roll.id)
        end, function()
            ns.SetRolled(roll.key, roll.id, not ns.IsRolled(roll.key, roll.id))
            ns.Refresh()
            return MenuResponse.CloseAll
        end)
    end)
end

local function RowMenu(frame, row)
    local tick = row.tooLow or row.accepted
    local enchant = #ns.Options(row, 'enchant') > 0
    local gem = #ns.Options(row, 'gem') > 0
    if not (tick or enchant or gem) then
        return
    end
    MenuUtil.CreateContextMenu(frame, function(_, menu)
        menu:CreateTitle(row.name)
        if tick then
            menu:CreateCheckbox(('Good enough for me at %d'):format(row.level), function()
                return row.accepted == true
            end, function()
                ns.SetAccepted(row, not row.accepted)
                ns.Refresh()
                return MenuResponse.CloseAll
            end)
        end
        if enchant then
            PickEntries(menu:CreateButton('Enchant'), row, 'enchant')
        end
        if gem then
            PickEntries(menu:CreateButton('Gem'), row, 'gem')
        end
    end)
end

-- A small tick on an icon: your best-in-slot piece is there
local function Tick(frame, icon, size, point)
    local holder = CreateFrame('Frame', nil, frame)
    holder:SetSize(size, size)
    holder:SetPoint('CENTER', icon, point, point:find('LEFT') and 2 or -2, point:find('TOP') and -2 or 2)
    local back = holder:CreateTexture(nil, 'ARTWORK')
    back:SetTexture(MEDIA .. 'dot.png')
    back:SetVertexColor(0, 0, 0)
    back:SetAllPoints()
    local mark = holder:CreateTexture(nil, 'OVERLAY')
    mark:SetAtlas('common-icon-checkmark')
    mark:SetDesaturated(true)
    mark:SetPoint('CENTER')
    mark:SetSize(size - 3, size - 3)
    ns.WithAccent(function(r, g, b)
        mark:SetVertexColor(r, g, b)
    end)
    return holder
end

-- A line you can point at (item tooltip) and click (pick it, show its boss, or link it in chat)
local function RowFrame(parent, height)
    local frame = CreateFrame('Button', nil, parent)
    frame:SetHeight(height)
    local hover = frame:CreateTexture(nil, 'HIGHLIGHT')
    hover:SetColorTexture(1, 1, 1, 0.08)
    hover:SetAllPoints()
    frame:SetScript('OnEnter', ns.ShowItem)
    frame:SetScript('OnLeave', ns.HideItem)
    frame:SetScript('OnClick', function(self)
        local row = self.row
        if row and not row.unmatched and IsModifiedClick() then
            local _, link = C_Item.GetItemInfo(row.link)
            if link then
                HandleModifiedItemClick(link)
            end
        elseif ns.PicksFirst(self) then
            picked = self.index
            ns.Refresh()
        elseif row and row.dropID then
            ns.OpenJournal(row.dropID)
        end
    end)
    frame:SetScript('OnMouseUp', function(self, button)
        local row = self.row
        if button == 'RightButton' and row and self.roll then
            RollMenu(self, row, self.roll)
        elseif button == 'RightButton' and row and row.listItem and not row.unmatched then
            RowMenu(self, row)
        end
    end)
    return frame
end

local function Icon(parent, size)
    local icon = parent:CreateTexture(nil, 'ARTWORK')
    icon:SetSize(size, size)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    return icon
end

local function Header(pane, columns)
    for _, column in ipairs(columns) do
        local text = Text(pane, 'GameFontHighlightSmall', column.justify)
        text:SetPoint('TOPLEFT', column.x, -8)
        text:SetWidth(column.width)
        text:SetText(column.label)
        Color(text, COLORS.gray)
    end
    local line = pane:CreateTexture(nil, 'ARTWORK')
    line:SetColorTexture(1, 1, 1, 0.12)
    line:SetPoint('TOPLEFT', 1, -27)
    line:SetPoint('TOPRIGHT', -1, -27)
    line:SetHeight(1)
end

-------------------------------------------------------------------------------
-- Slim list
-------------------------------------------------------------------------------

local function BuildSlim(parent)
    local view = CreateFrame('Frame', nil, parent)
    view:SetAllPoints()

    local details = Pane(view)
    details:SetPoint('BOTTOMLEFT', SIDE, FOOTER)
    details:SetPoint('BOTTOMRIGHT', -SIDE, FOOTER)
    details:SetHeight(104)
    local lines = {}
    for i = 1, 5 do
        lines[i] = Text(details, i == 1 and 'GameFontHighlight')
        lines[i]:SetPoint('TOPLEFT', 8, -8 - (i - 1) * 18)
        lines[i]:SetPoint('RIGHT', -8, 0)
    end
    view.details = lines

    -- The enchant and gem lines are dropdowns where you can pick another one
    local drops = {}
    for i = 3, 5 do
        local drop = CreateFrame('Button', nil, details)
        drop:SetPoint('TOPLEFT', 5, -6 - (i - 1) * 18)
        drop:SetPoint('RIGHT', -5, 0)
        drop:SetHeight(17)
        local back = drop:CreateTexture(nil, 'BACKGROUND', nil, 3)
        back:SetColorTexture(1, 1, 1, 0.06)
        back:SetAllPoints()
        local hover = drop:CreateTexture(nil, 'HIGHLIGHT')
        hover:SetColorTexture(1, 1, 1, 0.08)
        hover:SetAllPoints()
        local arrow = drop:CreateTexture(nil, 'ARTWORK')
        arrow:SetTexture('Interface\\Buttons\\Arrow-Down-Up')
        arrow:SetSize(12, 12)
        arrow:SetPoint('RIGHT', -4, -2)
        drop:SetScript('OnClick', function(self)
            MenuUtil.CreateContextMenu(self, function(_, menu)
                menu:CreateTitle(self.kind == 'gem' and 'Gem' or 'Enchant')
                PickEntries(menu, self.row, self.kind)
            end)
        end)
        drops[i] = drop
    end
    view.drops = drops

    local pane = Pane(view)
    pane:SetPoint('TOPLEFT', SIDE, -TOP)
    pane:SetPoint('BOTTOMRIGHT', details, 'TOPRIGHT', 0, 6)
    local inner = 384 - 2 * SIDE
    local columns = { { label = 'Item', x = 8, width = 150 } }
    for i, label in ipairs({ 'Ench', 'Gem', 'Emb' }) do
        columns[i + 1] = { label = label, x = inner - 8 - (4 - i) * 36 + 4, width = 32, justify = 'CENTER' }
    end
    Header(pane, columns)

    view.rows = {}
    for i = 1, MAX_ROWS do
        local frame = RowFrame(pane, 25)
        frame:SetPoint('TOPLEFT', 1, -32 - (i - 1) * 25)
        frame:SetPoint('RIGHT', -1, 0)
        frame.index = i
        frame.selected = frame:CreateTexture(nil, 'BACKGROUND', nil, 3)
        frame.selected:SetAllPoints()
        ns.WithAccent(function(r, g, b)
            frame.selected:SetColorTexture(r, g, b, 0.15)
        end)
        frame.low = frame:CreateTexture(nil, 'ARTWORK')
        frame.low:SetTexture(MEDIA .. 'up.png')
        frame.low:SetVertexColor(unpack(COLORS.missing))
        frame.low:SetSize(12, 12)
        frame.low:SetPoint('LEFT', 7, 0)
        frame.icon = Icon(frame, 18)
        frame.icon:SetPoint('LEFT', 23, 0)
        frame.check = Tick(frame, frame.icon, 11, 'BOTTOMRIGHT')
        frame.name = Text(frame)
        frame.name:SetPoint('LEFT', 46, 0)
        frame.name:SetPoint('RIGHT', -120, 0)
        frame.dots = {}
        for n, column in ipairs({ columns[2], columns[3], columns[4] }) do
            local dot = frame:CreateTexture(nil, 'ARTWORK')
            dot:SetSize(10, 10)
            dot:SetPoint('CENTER', frame, 'LEFT', column.x + column.width / 2 - 1, 0)
            frame.dots[n] = dot
        end
        view.rows[i] = frame
    end

    function view.Paint()
        for i, frame in ipairs(view.rows) do
            local row = rows[i]
            frame.row = row
            frame:SetShown(row ~= nil)
            if row then
                frame.selected:SetShown(i == picked)
                frame.check:SetShown(row.achieved == true)
                frame.low:SetShown(row.tooLow == true)
                frame.icon:SetTexture(row.icon)
                frame.icon:SetDesaturated(not row.owned)
                frame.name:SetText(row.name)
                Color(frame.name, NameColor(row))
                PaintDot(frame.dots[1], row.enchant)
                PaintDot(frame.dots[2], row.gem)
                PaintDot(frame.dots[3], row.embellishment)
            end
        end
        local row = rows[picked]
        for i, line in ipairs(lines) do
            line:SetText('')
            line:SetPoint('RIGHT', -8, 0)
            if drops[i] then
                drops[i]:Hide()
            end
        end
        if row then
            lines[1]:SetText(row.name)
            Color(lines[1], NameColor(row))
            local about = { row.slot, not row.tooLow and not row.accepted and row.level and tostring(row.level) or nil }
            table.insert(about, PlaceText(row))
            lines[2]:SetText(table.concat(about, '  ·  '))
            Color(lines[2], row.tooLow and COLORS.missing or COLORS.gray)
            local n = 3
            for _, extra in ipairs({
                { row.enchant, COLORS.enchant, 'enchant' },
                { row.gem, COLORS.gem, 'gem' },
                { row.embellishment, COLORS.enchant },
            }) do
                local kind = extra[3]
                local choosable = kind and not row.unmatched and #ns.Options(row, kind) > 0
                if extra[1] or choosable then
                    local text, color = ExtraText(extra[1], extra[2])
                    if not extra[1] then
                        text = kind == 'gem' and 'Pick a gem' or 'Pick an enchant'
                    end
                    lines[n]:SetText(text)
                    Color(lines[n], color)
                    if choosable then
                        lines[n]:SetPoint('RIGHT', -24, 0)
                        drops[n].row, drops[n].kind = row, kind
                        drops[n]:Show()
                    end
                    n = n + 1
                end
            end
        end
    end
    return view
end

-------------------------------------------------------------------------------
-- Character sheet
-------------------------------------------------------------------------------

local function BuildSheet(parent)
    local view = CreateFrame('Frame', nil, parent)
    view:SetAllPoints()
    local pane = Pane(view)
    pane:SetPoint('TOPLEFT', SIDE, -TOP)
    pane:SetPoint('BOTTOMRIGHT', -SIDE, FOOTER)

    view.rows = {}
    for i = 1, MAX_ROWS do
        local column = i > 8 and 1 or 0
        local frame = RowFrame(pane, 58)
        frame:SetWidth(330)
        frame:SetPoint('TOPLEFT', 1 + column * 331, -7 - ((i - 1) % 8) * 58)
        frame.border = frame:CreateTexture(nil, 'BACKGROUND', nil, 3)
        frame.border:SetSize(38, 38)
        frame.border:SetPoint('LEFT', 7, 0)
        frame.icon = Icon(frame, 36)
        frame.icon:SetPoint('CENTER', frame.border)
        frame.level = frame:CreateFontString(nil, 'OVERLAY', 'NumberFontNormal')
        frame.level:SetPoint('BOTTOM', frame.icon, 'BOTTOM', 0, 2)
        frame.check = Tick(frame, frame.icon, 14, 'TOPRIGHT')
        frame.lines = {}
        for n = 1, 3 do
            local line = Text(frame, n == 1 and 'GameFontHighlight')
            line:SetPoint('TOPLEFT', 54, -5 - (n - 1) * 17)
            line:SetPoint('RIGHT', -8, 0)
            frame.lines[n] = line
        end
        view.rows[i] = frame
    end

    function view.Paint()
        local r, g, b = ns.Accent()
        for i, frame in ipairs(view.rows) do
            local row = rows[i]
            frame.row = row
            frame:SetShown(row ~= nil)
            if row then
                if row.tooLow then
                    frame.border:SetColorTexture(unpack(COLORS.missing))
                    frame.level:SetTextColor(unpack(COLORS.missing))
                elseif row.owned then
                    frame.border:SetColorTexture(r, g, b)
                    frame.level:SetTextColor(r, g, b)
                else
                    frame.border:SetColorTexture(0.2, 0.2, 0.2)
                    frame.level:SetTextColor(1, 1, 1)
                end
                frame.icon:SetTexture(row.icon)
                frame.icon:SetDesaturated(not row.owned)
                frame.check:SetShown(row.achieved == true)
                frame.level:SetText(row.level or '')
                frame.lines[1]:SetText(row.name)
                Color(frame.lines[1], NameColor(row))
                frame.lines[2]:SetText(row.slot .. '  ·  ' .. PlaceText(row))
                Color(frame.lines[2], row.tooLow and COLORS.missing or COLORS.gray)

                -- What is missing comes first, then what is wrong, since the line may be cut off
                local texts, wrong, others = {}, {}, {}
                for _, key in ipairs({ 'enchant', 'gem', 'embellishment' }) do
                    if row[key] then
                        local state = row[key].state
                        local group = state == 'missing' and texts or state == 'other' and wrong or others
                        table.insert(group, (ExtraText(row[key])))
                    end
                end
                Color(frame.lines[3], #texts > 0 and COLORS.missing or #wrong > 0 and COLORS.gray or COLORS.enchant)
                for _, group in ipairs({ wrong, others }) do
                    for _, text in ipairs(group) do
                        table.insert(texts, text)
                    end
                end
                frame.lines[3]:SetText(table.concat(texts, ' + '))
                if (row.enchant and row.enchant.wornLacks) or (row.gem and row.gem.wornLacks) then
                    Color(frame.lines[3], COLORS.missing)
                end
            end
        end
    end
    return view
end

-------------------------------------------------------------------------------
-- Wide table
-------------------------------------------------------------------------------

local function BuildTable(parent)
    local view = CreateFrame('Frame', nil, parent)
    view:SetAllPoints()
    local pane = Pane(view)
    pane:SetPoint('TOPLEFT', SIDE, -TOP)
    pane:SetPoint('BOTTOMRIGHT', -SIDE, FOOTER)
    local columns = {
        { label = 'Slot', x = 8, width = 56 },
        { label = 'Item', x = 74, width = 226 },
        { label = 'Where', x = 310, width = 144 },
        { label = 'Enchant or embellishment', x = 464, width = 206 },
        { label = 'Gem', x = 680, width = 216 },
    }
    Header(pane, columns)

    view.rows = {}
    for i = 1, MAX_ROWS do
        local frame = RowFrame(pane, 25)
        frame:SetPoint('TOPLEFT', 0, -32 - (i - 1) * 25)
        frame:SetPoint('RIGHT', 0, 0)
        frame.cells = {}
        for n, column in ipairs(columns) do
            local cell = Text(frame)
            local indent = n == 2 and 24 or 0
            cell:SetPoint('LEFT', column.x + indent, 0)
            cell:SetWidth(column.width - indent - (n == 2 and 30 or 0))
            frame.cells[n] = cell
        end
        frame.icon = Icon(frame, 18)
        frame.icon:SetPoint('LEFT', 74, 0)
        frame.check = Tick(frame, frame.icon, 11, 'BOTTOMRIGHT')
        frame.level = Text(frame, nil, 'RIGHT')
        frame.level:SetPoint('LEFT', 272, 0)
        frame.level:SetWidth(28)
        view.rows[i] = frame
    end

    function view.Paint()
        for i, frame in ipairs(view.rows) do
            local row = rows[i]
            frame.row = row
            frame:SetShown(row ~= nil)
            if row then
                local cells = frame.cells
                frame.icon:SetTexture(row.icon)
                frame.icon:SetDesaturated(not row.owned)
                frame.check:SetShown(row.achieved == true)
                cells[1]:SetText(row.slot)
                Color(cells[1], COLORS.gray)
                cells[2]:SetText(row.name)
                Color(cells[2], NameColor(row))
                frame.level:SetText(row.level or '')
                Color(frame.level, COLORS.gray)
                cells[3]:SetText(PlaceText(row))
                if row.tooLow then
                    Color(cells[3], COLORS.missing)
                elseif row.owned then
                    cells[3]:SetTextColor(ns.Accent())
                else
                    Color(cells[3], COLORS.gray)
                end
                -- An item can have both; the one that needs something wins
                local extra, other = row.enchant or row.embellishment, row.embellishment
                if other and (other.state == 'missing' or other.state == 'other' and extra.state ~= 'missing') then
                    extra = other
                end
                local text, color = ExtraText(extra, COLORS.enchant)
                cells[4]:SetText(text)
                Color(cells[4], color)
                text, color = ExtraText(row.gem, COLORS.gem)
                cells[5]:SetText(text)
                Color(cells[5], color)
            end
        end
    end
    return view
end

-------------------------------------------------------------------------------
-- To get
-------------------------------------------------------------------------------

local PAGES = {
    { key = 'dungeons', label = 'Dungeons', empty = 'Nothing left to get from dungeons.' },
    { key = 'raids', label = 'Raids', empty = 'Nothing left to get from raids.' },
    { key = 'other', label = 'Other', empty = 'Nothing to upgrade, craft or buy.' },
    { key = 'bonus', label = 'Bonus roll', empty = 'No boss or dungeon has anything on your list left to roll.' },
}
local BONUS_HEAD = 46 -- The line with loot spec and Voidcores, and the filter buttons
local FILTERS = {
    { key = 'all', label = 'All' },
    { key = 'dungeons', label = 'Dungeons' },
    { key = 'raids', label = 'Raid bosses' },
}

local function BuildToGet(parent)
    local view = CreateFrame('Frame', nil, parent)
    view:SetAllPoints()
    local pane = Pane(view)
    pane:SetPoint('TOPLEFT', SIDE, -TOP - 26)
    pane:SetPoint('BOTTOMRIGHT', -SIDE, FOOTER)

    local scroll = CreateFrame('ScrollFrame', nil, pane, 'ScrollFrameTemplate')
    scroll:SetPoint('TOPLEFT', 1, -4)
    scroll:SetPoint('BOTTOMRIGHT', -20, 4)
    if scroll.ScrollBar then
        ns.Style('scrollBars', scroll.ScrollBar)
    end
    local content = CreateFrame('Frame', nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    view.lines = {}

    -- Only on the bonus roll page
    local head = CreateFrame('Frame', nil, view)
    head:SetPoint('TOPLEFT', SIDE, -TOP - 26)
    head:SetPoint('RIGHT', -SIDE, 0)
    head:SetHeight(BONUS_HEAD)
    head:Hide()
    head.spec = Text(head)
    head.spec:SetPoint('TOPLEFT', 2, -2)
    head.cores = Text(head, nil, 'RIGHT')
    head.cores:SetPoint('TOPRIGHT', -2, -2)
    head.filters = {}
    for i, info in ipairs(FILTERS) do
        head.filters[info.key] = Tab(head, info.label, 80, 22, function()
            ns.db.bonusFilter = info.key
            scroll:SetVerticalScroll(0)
            ns.Refresh()
        end)
    end
    head.difficulty = Button(head, '', 80, function(button)
        MenuUtil.CreateContextMenu(button, function(_, menu)
            menu:CreateTitle('Raid difficulty')
            for _, difficulty in ipairs(ns.RAID_ROLLS) do
                menu:CreateRadio(difficulty.label, function()
                    return ns.RaidRoll() == difficulty
                end, function()
                    ns.db.bonusDifficulty = difficulty.id
                    ns.Refresh()
                    return MenuResponse.CloseAll
                end)
            end
        end)
    end)

    view.tabs = {}
    for i, info in ipairs(PAGES) do
        local button = Tab(view, info.label, 120, 22, function()
            page = info.key
            scroll:SetVerticalScroll(0)
            ns.Refresh()
        end)
        view.tabs[info.key] = button
    end

    -- Names the tabs, and returns the open one
    local function PaintTabs(groups)
        local items, filled = {}, {}
        for _, group in ipairs(groups) do
            local key = group.page or 'other'
            filled[key] = true
            for _, line in ipairs(group.lines) do
                items[key] = (items[key] or 0) + (line.row and 1 or 0)
            end
        end
        local open
        for _, info in ipairs(PAGES) do
            if page == info.key or (not page and not open and filled[info.key]) then
                open = info
            end
        end
        open = open or PAGES[1]
        local width = math.floor((View().width - 2 * SIDE - 4 * (#PAGES - 1)) / #PAGES)
        for i, info in ipairs(PAGES) do
            local button = view.tabs[info.key]
            button:SetWidth(width)
            button:SetPoint('TOPLEFT', SIDE + (i - 1) * (width + 4), -TOP)
            button:SetText(info.key == 'bonus' and info.label or ('%s (%d)'):format(info.label, items[info.key] or 0))
            button:SetChosen(info == open)
        end
        return open
    end

    local function Line(i)
        local frame = view.lines[i]
        if not frame then
            frame = RowFrame(content, 24)
            frame.what = Text(frame)
            frame.where = Text(frame, nil, 'RIGHT')
            view.lines[i] = frame
        end
        return frame
    end

    function view.Paint(groups)
        local width = View().width - 2 * SIDE - 21
        content:SetWidth(width)
        local used, y = 0, 0
        local function Add(what, where, whatColor, row, isTitle, roll)
            used = used + 1
            local frame = Line(used)
            frame:EnableMouse(row ~= nil)
            frame.row, frame.roll = row, roll
            ns.SetFont(frame.what, isTitle and 'GameFontHighlight' or 'GameFontHighlightSmall')
            frame.what:SetText(what)
            Color(frame.what, whatColor)
            frame.where:SetText(where or '')
            Color(frame.where, COLORS.gray)

            -- Names are never cut off: without room for both, "where" goes on a line below
            local room = width - 16
            local whatWidth = math.min(math.ceil(frame.what:GetUnboundedStringWidth()) + 1, room)
            local whereWidth = math.ceil(frame.where:GetUnboundedStringWidth()) + 1
            local height = isTitle and 30 or 24
            frame.what:ClearAllPoints()
            frame.where:ClearAllPoints()
            if whatWidth + 10 + whereWidth <= room then
                frame.what:SetPoint('LEFT', 8, 0)
                frame.where:SetPoint('RIGHT', -8, 0)
            else
                height = height + 14
                frame.what:SetPoint('TOPLEFT', 8, -6)
                frame.where:SetPoint('BOTTOMRIGHT', -8, 5)
            end
            frame.what:SetWidth(whatWidth)
            frame.where:SetWidth(math.min(whereWidth, room))
            frame:SetPoint('TOPLEFT', 0, -y)
            frame:SetSize(width, height)
            frame:Show()
            y = y + height
        end
        local open = PaintTabs(groups)
        local bonus = open.key == 'bonus'
        head:SetShown(bonus)
        pane:SetPoint('TOPLEFT', SIDE, -TOP - 26 - (bonus and BONUS_HEAD or 0))

        local function PaintBonus()
            local data = ns.BonusRolls(rows)
            head.spec:SetText('Loot spec: ' .. data.spec)
            head.cores:SetText(data.cores and ('Voidcores: ' .. data.cores) or '')
            local each = math.floor((View().width - 2 * SIDE - 12) / 4)
            local filter = ns.db.bonusFilter or 'all'
            for i, info in ipairs(FILTERS) do
                local button = head.filters[info.key]
                button:SetWidth(each)
                button:SetPoint('TOPLEFT', (i - 1) * (each + 4), -20)
                button:SetChosen(info.key == filter)
            end
            head.difficulty:SetWidth(each)
            head.difficulty:SetPoint('TOPLEFT', 3 * (each + 4), -20)
            head.difficulty:SetText(ns.RaidRoll().short)

            local shown = 0
            for _, source in ipairs(data.sources) do
                if filter == 'all' or filter == source.page then
                    shown = shown + 1
                    Add(('%d. %s'):format(shown, source.title), ('%d%%'):format(source.percent), COLORS.white, nil, true)
                    view.lines[used].where:SetTextColor(ns.Accent())
                    Add(source.kind, ('%d of %d left are on your list'):format(source.wanted, source.left), COLORS.gray)
                    for _, item in ipairs(source.items) do
                        Add('   ' .. item.row.name, item.note, item.rolled and COLORS.dim or NameColor(item.row),
                            item.row, false, item.roll)
                    end
                end
            end
            if data.reading then
                Add('Reading the Adventure Guide...', '', COLORS.gray)
            elseif shown == 0 then
                Add(open.empty, '', COLORS.gray)
            end
            if data.hint then
                Add(data.hint, '', COLORS.missing)
            end
        end

        if bonus then
            PaintBonus()
        end
        for _, group in ipairs(bonus and {} or groups) do
            if (group.page or 'other') == open.key then
                Add(group.title, group.note, COLORS.white, nil, true)
                if group.best then
                    view.lines[used].where:SetTextColor(ns.Accent())
                end
                for _, line in ipairs(group.lines) do
                    local color = line.row and NameColor(line.row)
                        or (group.title == 'Buy now' and COLORS.missing or COLORS.enchant)
                    Add(line.what, line.where, color, line.row)
                end
            end
        end
        if bonus then
            -- Painted above
        elseif #rows == 0 then
            Add('There is no list for this spec.', '', COLORS.gray)
        elseif #groups == 0 then
            Add('You have everything on this list.', '', COLORS.gray)
        elseif used == 0 then
            Add(open.empty, '', COLORS.gray)
        end
        for i = used + 1, #view.lines do
            view.lines[i]:Hide()
        end
        content:SetHeight(math.max(y, 1))
    end
    return view
end

-------------------------------------------------------------------------------
-- Import
-------------------------------------------------------------------------------

local importer

local function Window(name, title, level)
    local frame = CreateFrame('Frame', name, UIParent, 'ButtonFrameTemplate')
    ButtonFrameTemplate_HidePortrait(frame)
    ButtonFrameTemplate_HideButtonBar(frame)
    frame.Inset:Hide()
    frame:SetTitle(title)
    frame:SetFrameStrata(level)
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag('LeftButton')
    frame:SetScript('OnDragStart', frame.StartMoving)
    frame:SetScript('OnDragStop', frame.StopMovingOrSizing)
    table.insert(UISpecialFrames, name) -- Closes with Escape
    return ns.Style('windows', frame)
end

ns.UI = { Tick = Tick, Text = Text, Button = Button, Pane = Pane, Tooltip = Tooltip, Window = Window }

local function OpenImporter()
    if not importer then
        importer = Window('BiSmithImport', 'Import a gear list', 'DIALOG')
        importer:SetSize(460, 320)
        importer:SetPoint('CENTER')
        local help = Text(importer)
        help:SetPoint('TOPLEFT', 12, -36)
        help:SetText('Paste a SimulationCraft gear list, for example from Raidbots.')

        local box = Pane(importer)
        box:SetPoint('TOPLEFT', SIDE, -56)
        box:SetPoint('BOTTOMRIGHT', -SIDE, 44)
        local scroll = CreateFrame('ScrollFrame', nil, box, 'ScrollFrameTemplate')
        scroll:SetPoint('TOPLEFT', 6, -6)
        scroll:SetPoint('BOTTOMRIGHT', -22, 6)
        if scroll.ScrollBar then
            ns.Style('scrollBars', scroll.ScrollBar)
        end
        local edit = CreateFrame('EditBox', nil, scroll)
        edit:SetMultiLine(true)
        edit:SetAutoFocus(false)
        edit:SetFontObject('GameFontHighlightSmall')
        edit:SetWidth(410)
        edit:SetScript('OnEscapePressed', function()
            importer:Hide()
        end)
        scroll:SetScrollChild(edit)
        box:EnableMouse(true)
        box:SetScript('OnMouseDown', function()
            edit:SetFocus()
        end)
        importer.edit = edit

        local message = Text(importer)
        message:SetPoint('BOTTOMLEFT', 12, 18)
        message:SetPoint('RIGHT', -200, 0)
        Color(message, COLORS.error)
        importer.message = message

        local cancel = Button(importer, 'Cancel', 80, function()
            importer:Hide()
        end)
        cancel:SetPoint('BOTTOMRIGHT', -SIDE, 12)
        importer.accept = Button(importer, 'Import', 80, function()
            local list, problem = ns.ReadSimC(edit:GetText() or '')
            local choice = ns.Choice()
            if not list or not choice then
                message:SetText(problem or 'Pick a specialization first.')
                return
            end
            choice.import, choice.list = list, 'import'
            picked = 1
            importer:Hide()
            ns.Refresh()
        end)
        importer.accept:SetPoint('RIGHT', cancel, 'LEFT', -6, 0)
    end
    importer.message:SetText('')
    importer.edit:SetText('')
    importer:Show()
    importer:Raise()
    importer.edit:SetFocus()
end

-- The game can't open web pages, so the address is shown ready to copy
StaticPopupDialogs.BISMITH_GUIDE_LINK = {
    text = 'The guide on Icy Veins. Press Ctrl+C to copy the link.',
    button1 = CLOSE,
    hasEditBox = true,
    editBoxWidth = 350,
    OnShow = function(self, url)
        local edit = self:GetEditBox()
        edit:SetText(url)
        edit:SetFocus()
        edit:HighlightText()
    end,
    EditBoxOnEscapePressed = function(edit)
        edit:GetParent():Hide()
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

local function OpenListMenu(button)
    local choice, guide = ns.Choice(), ns.Lists and ns.Lists[ns.SpecID() or 0]
    MenuUtil.CreateContextMenu(button, function(_, menu)
        menu:CreateTitle('Ready-made list')
        if not choice then
            menu:CreateTitle('Pick a specialization first')
            return
        end
        local function Add(label, list, set)
            menu:CreateRadio(label, function()
                return choice.list == list and (list == 'import' or choice.set == set)
            end, function()
                choice.list, choice.set, picked = list, set or choice.set, 1
                ns.Refresh()
            end)
        end
        for index, set in ipairs(guide and guide.sets or {}) do
            for _, kind in ipairs(ns.KINDS) do
                Add(set.hero and (kind.label .. ', ' .. set.hero) or kind.label, kind.key, index)
            end
        end
        if choice.import then
            Add('Imported', 'import')
        end
        if guide then
            menu:CreateDivider()
            menu:CreateTitle(('Lists by Icy Veins, %s, patch %s'):format(guide.gear.date or '?', guide.gear.patch or '?'))
            menu:CreateButton('Link to this guide', function()
                StaticPopup_Show('BISMITH_GUIDE_LINK', nil, nil, guide.gear.url)
            end)
        end
    end)
end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------

-- Pinned by its top left corner, so it stays there when the size changes.
local function Pin(left, top)
    window:ClearAllPoints()
    window:SetPoint('TOPLEFT', UIParent, 'BOTTOMLEFT', left, top)
end

local function SavePosition()
    local left, top = window:GetLeft(), window:GetTop()
    if left and top then
        ns.db.left, ns.db.top = left, top
        Pin(left, top)
    end
end

local function SetView(key)
    ns.db.view = key
    ns.Refresh()
end

local function Build()
    window = Window('BiSmithWindow', 'BiSmith', 'HIGH')
    ns.window = window
    window:SetScript('OnDragStop', function(self)
        self:StopMovingOrSizing()
        SavePosition()
    end)
    window:SetScript('OnShow', function()
        ns.Refresh()
        ns.ReadJournal()
    end)

    -- View buttons, in the title strip
    window.views = {}
    for i, view in ipairs(VIEWS) do
        local button = CreateFrame('Button', nil, window)
        button:SetSize(18, 18)
        button:SetPoint('TOPRIGHT', -30 - (#VIEWS - i) * 22, -3)
        button:SetFrameLevel(window.CloseButton:GetFrameLevel() + 1)
        button.icon = button:CreateTexture(nil, 'ARTWORK')
        button.icon:SetTexture(MEDIA .. view.icon)
        button.icon:SetAllPoints()
        local hover = button:CreateTexture(nil, 'HIGHLIGHT')
        hover:SetColorTexture(1, 1, 1, 0.12)
        hover:SetAllPoints()
        button:SetScript('OnClick', function()
            SetView(view.key)
        end)
        Tooltip(button, view.label)
        window.views[view.key] = button
    end

    -- The options, a little apart from the views
    window.options = CreateFrame('Button', nil, window)
    window.options:SetSize(16, 16)
    window.options:SetPoint('RIGHT', window.views.slim, 'LEFT', -10, 0)
    window.options:SetFrameLevel(window.CloseButton:GetFrameLevel() + 1)
    local cog = window.options:CreateTexture(nil, 'ARTWORK')
    cog:SetTexture(MEDIA .. 'options.png')
    cog:SetVertexColor(0.65, 0.65, 0.65)
    cog:SetAllPoints()
    window.options:SetScript('OnClick', ns.ToggleOptions)
    Tooltip(window.options, 'Options')

    -- Tabs, the open one marked
    window.tabs = {}
    for i, info in ipairs({ { key = 'gear', label = 'Gear', width = 64 }, { key = 'get', label = 'To get', width = 90 } }) do
        local button = Tab(window, info.label, info.width, 24, function()
            tab = info.key
            ns.Refresh()
        end)
        button:SetPoint('TOPLEFT', i == 1 and SIDE or SIDE + 66, -32)
        window.tabs[info.key] = button
    end

    window.import = Button(window, 'Import', 62, OpenImporter)
    window.import:SetPoint('TOPRIGHT', -SIDE, -33)
    window.list = Button(window, 'List', 120, OpenListMenu)
    window.list:SetPoint('RIGHT', window.import, 'LEFT', -4, 0)

    window.footer = Text(window)
    window.count = Text(window, nil, 'RIGHT')
    window.count:SetPoint('BOTTOMRIGHT', -10, 10)
    window.footer:SetPoint('BOTTOMLEFT', 10, 10)
    window.footer:SetPoint('RIGHT', window.count, 'LEFT', -8, 0)

    window.pages = {
        slim = BuildSlim(window),
        sheet = BuildSheet(window),
        table = BuildTable(window),
        get = BuildToGet(window),
    }
end

-- Draws everything again. Does nothing while the window is closed.
function ns.Refresh()
    if not window or not window:IsShown() then
        return
    end
    local title, gaps
    rows, title, gaps = ns.BuildRows()
    picked = math.min(picked, math.max(#rows, 1))
    local groups, missing = ns.ToGet(rows)
    ns.AddWornGroup(groups, gaps)

    local view = View()
    local extraRows = view.key == 'sheet' and 0 or math.max(0, #rows - LINE_ROWS)
    window:SetSize(view.width, view.height + extraRows * view.rowHeight)

    local r, g, b = ns.Accent()
    for key, button in pairs(window.views) do
        if key == view.key then
            button.icon:SetVertexColor(r, g, b)
        else
            button.icon:SetVertexColor(0.65, 0.65, 0.65)
        end
    end
    for key, button in pairs(window.tabs) do
        button:SetChosen(key == tab)
    end
    window.tabs.get:SetText(('To get (%d)'):format(missing))
    window.list:SetWidth(view.key == 'slim' and 120 or 170)
    window.list:SetText(view.key == 'slim' and title or 'List: ' .. title)

    local shown = tab == 'get' and 'get' or view.key
    for key, page in pairs(window.pages) do
        page:SetShown(key == shown)
    end
    window.pages[shown].Paint(groups)

    local now = ns.AddNow(rows, gaps)
    if #now > 0 then
        window.footer:SetText('Add now: ' .. table.concat(now, ', '))
        Color(window.footer, COLORS.missing)
    else
        window.footer:SetText(#rows > 0 and 'Nothing to add right now' or '')
        Color(window.footer, COLORS.gray)
    end
    window.count:SetText(#rows > 0 and ('%d of %d done'):format(#rows - missing, #rows) or '')
end

function ns.IsOpen()
    return window ~= nil and window:IsShown()
end

function ns.Toggle()
    if not window then
        Build()
        local view = View()
        window:SetSize(view.width, view.height)
        Pin(
            ns.db.left or (UIParent:GetWidth() - view.width) / 2,
            ns.db.top or (UIParent:GetHeight() + view.height) / 2
        )
        -- A new frame is already shown, so OnShow has not run
        ns.Refresh()
        ns.ReadJournal()
    else
        window:SetShown(not window:IsShown())
    end
end

-- Opens the window on "To get", or closes it if that is what it shows.
function ns.ToggleToGet()
    if ns.IsOpen() and tab == 'get' then
        window:Hide()
        return
    end
    tab = 'get'
    if ns.IsOpen() then
        ns.Refresh()
    else
        ns.Toggle()
    end
end
