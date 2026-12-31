-- The "To get" page, in two layouts you can switch between:
--   list    a header for each boss or dungeon, items in columns: slot, icon, name
--   icons   a block for each boss or dungeon with its items as icons
-- "Other" has things that are not items, so it is always a list.
local _, ns = ...

local UI, COLORS = ns.UI, ns.COLORS
local Text, Color, Button = UI.Text, UI.Color, UI.Button
local TOP, SIDE, FOOTER = UI.TOP, UI.SIDE, UI.FOOTER

local PAGES = {
    { key = 'dungeons', label = 'Dungeons', empty = 'Nothing left to get from dungeons.', layouts = true },
    { key = 'raids', label = 'Raids', empty = 'Nothing left to get from raids.', layouts = true },
    { key = 'other', label = 'Other', empty = 'Nothing to upgrade, craft or buy.' },
    { key = 'bonus', label = 'Bonus roll', empty = 'No boss or dungeon has anything on your list left to roll.',
        layouts = true },
}
local FILTERS = {
    { key = 'all', label = 'All' },
    { key = 'dungeons', label = 'Dungeons' },
    { key = 'raids', label = 'Raid bosses' },
}
local LAYOUTS = { { key = 'list', label = 'List' }, { key = 'icons', label = 'Icons' } }
local HEAD_ROW = 24 -- Above the pane: the layout buttons, and on "Bonus roll" the filters
local CATALYST = { 0.56, 0.82, 1 }
local TILE_WIDTH, TILE_HEIGHT, TILE_ICON = 62, 66, 34
local SLOT_X, ICON_X, NAME_X = 8, 68, 92 -- The columns of an item line

local page -- The part you picked. nil: the first one with something in it

local function Layout(key)
    return ns.db.layouts and ns.db.layouts[key] or 'list'
end

local function IconOf(row)
    return row.icon or C_Item.GetItemIconByID(tonumber((row.link or ''):match('item:(%d+)')) or 0) or 134400
end

-- Lines and tiles are used again each time the page is drawn
local function NewLine(parent)
    local frame = UI.RowFrame(parent, 24)
    frame.back = frame:CreateTexture(nil, 'BACKGROUND', nil, 2)
    frame.back:SetAllPoints()
    frame.strip = frame:CreateTexture(nil, 'BORDER')
    frame.strip:SetPoint('TOPLEFT')
    frame.strip:SetPoint('BOTTOMLEFT')
    frame.strip:SetWidth(3)
    frame.what = Text(frame)
    frame.where = Text(frame, nil, 'RIGHT')
    frame.slot = Text(frame)
    frame.sub = Text(frame)
    frame.tag = Text(frame)
    frame.icon = frame:CreateTexture(nil, 'ARTWORK')
    frame.icon:SetSize(18, 18)
    frame.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    frame.track = frame:CreateTexture(nil, 'ARTWORK')
    frame.track:SetColorTexture(1, 1, 1, 0.12)
    frame.fill = frame:CreateTexture(nil, 'ARTWORK', nil, 1)
    return frame
end

local function NewTile(parent)
    local tile = UI.RowFrame(parent, TILE_HEIGHT)
    tile:SetWidth(TILE_WIDTH)
    tile.edge = tile:CreateTexture(nil, 'BORDER')
    tile.edge:SetSize(TILE_ICON + 2, TILE_ICON + 2)
    tile.edge:SetPoint('TOP', 0, -3)
    tile.icon = tile:CreateTexture(nil, 'ARTWORK')
    tile.icon:SetSize(TILE_ICON, TILE_ICON)
    tile.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    tile.icon:SetPoint('CENTER', tile.edge, 'CENTER')
    tile.slot = Text(tile, nil, 'CENTER')
    tile.slot:SetPoint('TOP', 0, -40)
    tile.slot:SetWidth(TILE_WIDTH)
    tile.note = Text(tile, nil, 'CENTER')
    tile.note:SetPoint('TOP', 0, -53)
    tile.note:SetWidth(TILE_WIDTH)
    return tile
end

local function Width(text)
    return math.ceil(text:GetUnboundedStringWidth()) + 1
end

function ns.BuildToGet(parent)
    local view = CreateFrame('Frame', nil, parent)
    view:SetAllPoints()
    local pane = UI.Pane(view)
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
    view.lines, view.tiles = {}, {}

    local function Redraw()
        scroll:SetVerticalScroll(0)
        ns.Refresh()
    end

    local head = CreateFrame('Frame', nil, view)
    head:SetPoint('TOPLEFT', SIDE, -TOP - 26)
    head:SetPoint('RIGHT', -SIDE, 0)
    head.info = Text(head)
    head.info:SetPoint('TOPLEFT', 2, -5)
    head.layouts = {}
    for i, info in ipairs(LAYOUTS) do
        local button = UI.Tab(head, info.label, 54, 20, function()
            ns.db.layouts = ns.db.layouts or {}
            ns.db.layouts[view.open] = info.key
            Redraw()
        end)
        button:SetPoint('TOPRIGHT', -(#LAYOUTS - i) * 58, 0)
        head.layouts[info.key] = button
    end
    head.filters = {}
    for _, info in ipairs(FILTERS) do
        head.filters[info.key] = UI.Tab(head, info.label, 80, 22, function()
            ns.db.bonusFilter = info.key
            Redraw()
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
    for _, info in ipairs(PAGES) do
        view.tabs[info.key] = UI.Tab(view, info.label, 120, 22, function()
            page = info.key
            Redraw()
        end)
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
        local width = math.floor((UI.Width() - 2 * SIDE - 4 * (#PAGES - 1)) / #PAGES)
        for i, info in ipairs(PAGES) do
            local button = view.tabs[info.key]
            button:SetWidth(width)
            button:SetPoint('TOPLEFT', SIDE + (i - 1) * (width + 4), -TOP)
            button:SetText(info.key == 'bonus' and info.label or ('%s (%d)'):format(info.label, items[info.key] or 0))
            button:SetChosen(info == open)
        end
        return open
    end

    local function PaintHead(open, bonus)
        view.open = open.key
        head:SetShown(open.layouts == true)
        local height = open.layouts and HEAD_ROW or 0
        for _, info in ipairs(LAYOUTS) do
            head.layouts[info.key]:SetChosen(Layout(open.key) == info.key)
        end
        head.info:SetText(bonus and ('Loot spec: ' .. bonus.spec
            .. (bonus.cores and '  ·  Voidcores: ' .. bonus.cores or '')) or '')
        local each = math.floor((UI.Width() - 2 * SIDE - 12) / 4)
        local filter = ns.db.bonusFilter or 'all'
        for i, info in ipairs(FILTERS) do
            local button = head.filters[info.key]
            button:SetShown(bonus ~= nil)
            button:SetWidth(each)
            button:SetPoint('TOPLEFT', (i - 1) * (each + 4), -HEAD_ROW)
            button:SetChosen(info.key == filter)
        end
        head.difficulty:SetShown(bonus ~= nil)
        head.difficulty:SetWidth(each)
        head.difficulty:SetPoint('TOPLEFT', 3 * (each + 4), -HEAD_ROW)
        if bonus then
            head.difficulty:SetText(ns.RaidRoll().short)
            height = height + HEAD_ROW + 2
        end
        head:SetHeight(math.max(height, 1))
        pane:SetPoint('TOPLEFT', SIDE, -TOP - 26 - height)
    end

    ---------------------------------------------------------------------------
    -- Drawing from the top down
    ---------------------------------------------------------------------------

    local width, used, tiles, y, stripe = 0, 0, 0, 0, false

    local function Line(row, roll)
        used = used + 1
        local frame = view.lines[used]
        if not frame then
            frame = NewLine(content)
            view.lines[used] = frame
        end
        frame.row, frame.roll = row, roll
        frame:EnableMouse(row ~= nil)
        for _, part in ipairs({ 'back', 'strip', 'slot', 'sub', 'tag', 'icon', 'track', 'fill' }) do
            frame[part]:Hide()
        end
        frame.what:ClearAllPoints()
        frame.where:ClearAllPoints()
        frame.what:SetWordWrap(false)
        frame.sub:SetWordWrap(false)
        frame.where:SetText('')
        Color(frame.where, COLORS.gray)
        ns.SetFont(frame.what, 'GameFontHighlightSmall')
        ns.SetFont(frame.where, 'GameFontHighlightSmall')
        return frame
    end

    local function Place(frame, height)
        frame:SetPoint('TOPLEFT', 0, -y)
        frame:SetSize(width, height)
        frame:Show()
        y = y + height
    end

    local function Put(text, value, color)
        text:ClearAllPoints()
        text:SetText(value)
        text:SetWidth(Width(text))
        if color then
            Color(text, color)
        end
        text:Show()
    end

    -- A line of words: what on the left, where on the right
    local function Plain(what, where, color)
        local frame = Line()
        frame.what:SetText(what)
        Color(frame.what, color or COLORS.gray)
        frame.where:SetText(where or '')
        local room = width - 16
        local whatWidth, whereWidth = math.min(Width(frame.what), room), Width(frame.where)
        -- Without room for both, "where" goes on a line below
        local height = 24
        if whatWidth + 10 + whereWidth <= room then
            frame.what:SetPoint('LEFT', 8, 0)
            frame.where:SetPoint('RIGHT', -8, 0)
        else
            height = 38
            frame.what:SetPoint('TOPLEFT', 8, -6)
            frame.where:SetPoint('BOTTOMRIGHT', -8, 5)
        end
        frame.what:SetWidth(whatWidth)
        frame.where:SetWidth(math.min(whereWidth, room))
        Place(frame, height)
        return frame
    end

    -- The header of a raid, dungeon or boss. percent adds a bar for the chance.
    local function Band(title, sub, note, percent)
        if used > 0 then
            y = y + 4
        end
        local frame = Line()
        local r, g, b = ns.Accent()
        frame.back:SetColorTexture(1, 1, 1, 0.07)
        frame.back:Show()
        frame.strip:SetColorTexture(r, g, b, 1)
        frame.strip:Show()
        ns.SetFont(frame.what, 'GameFontHighlight')
        frame.what:SetText(title)
        Color(frame.what, COLORS.white)
        frame.what:SetWidth(Width(frame.what))
        frame.what:SetPoint('LEFT', 10, 0)
        if sub then
            Put(frame.sub, sub, COLORS.gray)
            frame.sub:SetPoint('LEFT', 18 + Width(frame.what), 0)
        end
        if percent then
            ns.SetFont(frame.where, 'GameFontHighlightLarge')
            frame.where:SetText(percent .. '%')
            frame.where:SetTextColor(r, g, b)
            frame.where:SetWidth(48)
            local bar = width > 500 and 90 or 46
            frame.track:ClearAllPoints()
            frame.track:SetPoint('RIGHT', -64, 0)
            frame.track:SetSize(bar, 5)
            frame.track:Show()
            frame.fill:ClearAllPoints()
            frame.fill:SetPoint('LEFT', frame.track, 'LEFT')
            frame.fill:SetSize(math.max(1, math.floor(bar * percent / 100)), 5)
            frame.fill:SetColorTexture(r, g, b, 1)
            frame.fill:SetShown(percent > 0)
        else
            frame.where:SetText(note or '')
            frame.where:SetWidth(Width(frame.where))
        end
        frame.where:SetPoint('RIGHT', -8, 0)
        Place(frame, 28)
        stripe = false
        return frame
    end

    -- A boss inside a raid
    local function Boss(name)
        local frame = Line()
        frame.what:SetText(name)
        Color(frame.what, COLORS.white)
        frame.what:SetWidth(Width(frame.what))
        frame.what:SetPoint('BOTTOMLEFT', 10, 4)
        Place(frame, 24)
        stripe = false
    end

    -- One item: slot, icon, name, "Catalyst", and a note on the right
    local function Item(item)
        local row = item.row
        local frame = Line(row, item.roll)
        if stripe then
            frame.back:SetColorTexture(1, 1, 1, 0.035)
            frame.back:Show()
        end
        stripe = not stripe
        frame.what:SetText(item.name)
        Color(frame.what, item.dim and COLORS.dim or UI.NameColor(row))
        local nameWidth = math.min(Width(frame.what), width - NAME_X - 8)
        frame.what:SetWidth(nameWidth)
        frame.where:SetText(item.note or '')
        local noteWidth = item.note and Width(frame.where) or 0
        frame.where:SetWidth(noteWidth)
        local tagWidth = 0
        if item.catalyst then
            Put(frame.tag, 'Catalyst', CATALYST)
            tagWidth = Width(frame.tag) + 8
        end
        Put(frame.slot, item.slot or '', COLORS.gray)
        frame.icon:SetTexture(IconOf(row))
        frame.icon:ClearAllPoints()
        frame.icon:Show()

        -- Names are never cut off: without room, the rest goes on a line below
        local two = NAME_X + nameWidth + tagWidth + (noteWidth > 0 and noteWidth + 10 or 0) + 8 > width
        local top = two and -5 or -3
        frame.slot:SetPoint('TOPLEFT', SLOT_X, top - 4)
        frame.icon:SetPoint('TOPLEFT', ICON_X, top)
        frame.what:SetPoint('TOPLEFT', NAME_X, top - 4)
        if two then
            frame.tag:SetPoint('BOTTOMLEFT', NAME_X, 4)
            frame.where:SetPoint('BOTTOMRIGHT', -8, 4)
        else
            frame.tag:SetPoint('TOPLEFT', NAME_X + nameWidth + 8, top - 4)
            frame.where:SetPoint('RIGHT', -8, 0)
        end
        Place(frame, two and 40 or 24)
    end

    -- A raid, dungeon or boss with its items as icons
    local function Block(title, sub, items, percent)
        local frame = Line()
        local left = math.min(180, math.floor(width * 0.34))
        local right = percent and 56 or 8
        local each = math.max(1, math.floor((width - left - right) / TILE_WIDTH))
        frame.back:SetColorTexture(1, 1, 1, stripe and 0.035 or 0.012)
        frame.back:Show()
        stripe = not stripe
        frame.what:SetText(title)
        Color(frame.what, COLORS.white)
        -- A long name takes a second line here, so that it is not cut off
        frame.what:SetWordWrap(true)
        frame.what:SetWidth(left - 14)
        frame.what:SetPoint('TOPLEFT', 10, -10)
        Put(frame.sub, sub or '', COLORS.gray)
        frame.sub:SetWordWrap(true)
        frame.sub:SetWidth(left - 14)
        frame.sub:SetPoint('TOPLEFT', frame.what, 'BOTTOMLEFT', 0, -3)
        if percent then
            ns.SetFont(frame.where, 'GameFontHighlightLarge')
            frame.where:SetText(percent .. '%')
            frame.where:SetTextColor(ns.Accent())
            frame.where:SetWidth(48)
            frame.where:SetPoint('TOPRIGHT', -8, -10)
        end
        for i, item in ipairs(items) do
            tiles = tiles + 1
            local tile = view.tiles[tiles]
            if not tile then
                tile = NewTile(content)
                view.tiles[tiles] = tile
            end
            local row = item.row
            tile.row, tile.roll = row, item.roll
            tile.icon:SetTexture(IconOf(row))
            tile.icon:SetDesaturated(item.dim == true)
            local color = item.dim and COLORS.dim or UI.NameColor(row)
            tile.edge:SetColorTexture(color[1], color[2], color[3], 1)
            tile.slot:SetText(item.slot or '')
            tile.note:SetText(item.short or '')
            Color(tile.note, item.short == 'Catalyst' and CATALYST or COLORS.gray)
            tile:ClearAllPoints()
            tile:SetPoint('TOPLEFT', left + ((i - 1) % each) * TILE_WIDTH,
                -(y + 2 + math.floor((i - 1) / each) * TILE_HEIGHT))
            tile:Show()
        end
        Place(frame, math.max(1, math.ceil(#items / each)) * TILE_HEIGHT + 6)
    end

    ---------------------------------------------------------------------------
    -- The pages
    ---------------------------------------------------------------------------

    -- A line of ns.ToGet as an item of a layout
    local function AsItem(line)
        local note = line.note
        return {
            row = line.row,
            name = line.what,
            slot = line.slot,
            note = note,
            catalyst = line.catalyst,
            -- Under an icon there is only room for a level or one word
            short = note and note:match('^%d+ of %d+') and note:match('^%d+ of %d+'):gsub(' of ', ' / ')
                or line.catalyst and 'Catalyst' or nil,
        }
    end

    local function AsRoll(entry)
        local row, note = entry.row, entry.note
        return {
            row = row,
            name = row.name,
            slot = row.slot,
            note = note,
            catalyst = row.item.catalystFrom ~= nil,
            short = entry.rolled and 'rolled' or (note:gsub('yours is', 'yours')),
            dim = entry.rolled,
            roll = entry.roll,
        }
    end

    -- The lines of a raid by boss, in the order they come
    local function Bosses(lines)
        local order, byName = {}, {}
        for _, line in ipairs(lines) do
            local boss = byName[line.boss]
            if not boss then
                boss = { name = line.boss, items = {} }
                byName[line.boss] = boss
                table.insert(order, boss)
            end
            table.insert(boss.items, AsItem(line))
        end
        return order
    end

    local function Count(items)
        return #items == 1 and '1 item' or (#items .. ' items')
    end

    local function PaintGroup(group, icons)
        if icons and not group.byBoss then
            local items = {}
            for _, line in ipairs(group.lines) do
                table.insert(items, AsItem(line))
            end
            Block(group.title, group.note, items)
            return
        end
        local band = Band(group.title, nil, group.note)
        if group.best then
            band.where:SetTextColor(ns.Accent())
        end
        if group.byBoss then
            for _, boss in ipairs(Bosses(group.lines)) do
                if icons then
                    Block(boss.name, Count(boss.items), boss.items)
                else
                    Boss(boss.name)
                    for _, item in ipairs(boss.items) do
                        Item(item)
                    end
                end
            end
            return
        end
        for _, line in ipairs(group.lines) do
            if line.row and line.slot then
                Item(AsItem(line))
            else
                Plain(line.what, line.where, group.title == 'Buy now' and COLORS.missing or COLORS.enchant)
            end
        end
    end

    local function PaintBonus(data, open, icons)
        local filter = ns.db.bonusFilter or 'all'
        local shown = 0
        for _, source in ipairs(data.sources) do
            if filter == 'all' or filter == source.page then
                shown = shown + 1
                local items = {}
                for _, entry in ipairs(source.items) do
                    table.insert(items, AsRoll(entry))
                end
                local title = ('%d. %s'):format(shown, source.title)
                local odds = ('%d of %d'):format(source.wanted, source.left)
                if icons then
                    Block(title, odds .. ' on your list', items, source.percent)
                else
                    Band(title, odds, nil, source.percent)
                    for _, item in ipairs(items) do
                        Item(item)
                    end
                end
            end
        end
        if data.reading then
            Plain('Reading the Adventure Guide...')
        elseif data.newSeason then
            Plain('BiSmith does not have the bonus rolls of this season yet.')
        elseif shown == 0 then
            Plain(open.empty)
        end
        if data.hint then
            Plain(data.hint, '', COLORS.missing)
        end
    end

    function view.Paint(groups, rows)
        width = UI.Width() - 2 * SIDE - 21
        content:SetWidth(width)
        used, tiles, y, stripe = 0, 0, 0, false

        local open = PaintTabs(groups)
        local bonus = open.key == 'bonus' and ns.BonusRolls(rows) or nil
        PaintHead(open, bonus)
        local icons = open.layouts and Layout(open.key) == 'icons'

        if bonus then
            PaintBonus(bonus, open, icons)
        else
            local any = false
            for _, group in ipairs(groups) do
                if (group.page or 'other') == open.key then
                    any = true
                    PaintGroup(group, icons)
                end
            end
            if #rows == 0 then
                Plain('There is no list for this spec.')
            elseif #groups == 0 then
                Plain('You have everything on this list.')
            elseif not any then
                Plain(open.empty)
            end
        end

        for i = used + 1, #view.lines do
            view.lines[i]:Hide()
        end
        for i = tiles + 1, #view.tiles do
            view.tiles[i]:Hide()
        end
        content:SetHeight(math.max(y, 1))
    end
    return view
end
