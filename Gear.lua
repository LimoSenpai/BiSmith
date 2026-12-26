-- What the list asks for, what you own, and what is still missing.
-- Nothing in here draws anything.
local _, ns = ...

ns.SLOTS = {
    { key = 'HEAD', label = 'Head' },
    { key = 'NECK', label = 'Neck' },
    { key = 'SHOULDER', label = 'Shoulder' },
    { key = 'BACK', label = 'Back' },
    { key = 'CHEST', label = 'Chest' },
    { key = 'WRIST', label = 'Wrist' },
    { key = 'HANDS', label = 'Hands' },
    { key = 'WAIST', label = 'Waist' },
    { key = 'LEGS', label = 'Legs' },
    { key = 'FEET', label = 'Feet' },
    { key = 'FINGER', label = 'Ring' },
    { key = 'TRINKET', label = 'Trinket' },
    { key = 'MAINHAND', label = 'Weapon' },
    { key = 'OFFHAND', label = 'Off hand' },
}
ns.KINDS = {
    { key = 'overall', label = 'Overall' },
    { key = 'raid', label = 'Raid' },
    { key = 'mythicPlus', label = 'Mythic+' },
}

local UNKNOWN_ICON = 134400 -- The red question mark
local EMBELLISHED = '8836' -- The bonus number that every embellished item has

-------------------------------------------------------------------------------
-- Which list
-------------------------------------------------------------------------------

function ns.SpecID()
    local GetSpec = C_SpecializationInfo and C_SpecializationInfo.GetSpecialization or GetSpecialization
    local GetInfo = C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo or GetSpecializationInfo
    local index = GetSpec()
    return index and GetInfo(index) or nil
end

-- What this character picked for the current spec. nil below level 10.
function ns.Choice()
    local spec = ns.SpecID()
    if not spec then
        return nil
    end
    local character = UnitGUID('player')
    local db = ns.db.characters
    db[character] = db[character] or {}
    db[character][spec] = db[character][spec] or { list = 'overall', set = 1 }
    return db[character][spec]
end

-- The items to show, and the name of the list.
function ns.CurrentList()
    local choice = ns.Choice()
    if not choice then
        return {}, 'No spec yet'
    end
    if choice.list == 'import' and choice.import then
        return choice.import, 'Imported'
    end
    local guide = ns.Lists and ns.Lists[ns.SpecID()]
    if not guide then
        return {}, 'No list'
    end
    local set = guide.sets[choice.set] or guide.sets[1]
    for _, kind in ipairs(ns.KINDS) do
        if kind.key == choice.list then
            return set[kind.key], set.hero and (kind.label .. ', ' .. set.hero) or kind.label
        end
    end
    return set.overall, 'Overall'
end

-------------------------------------------------------------------------------
-- What you own
-------------------------------------------------------------------------------

local function ItemID(link)
    return tonumber(link:match('item:(%d+)'))
end

-- itemID -> links, equipped ones first
local function OwnedItems()
    local owned = {}
    local function Add(link)
        local id = link and ItemID(link)
        if id then
            owned[id] = owned[id] or {}
            table.insert(owned[id], link)
        end
    end
    for slot = INVSLOT_FIRST_EQUIPPED, INVSLOT_LAST_EQUIPPED do
        Add(GetInventoryItemLink('player', slot))
    end
    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            Add(C_Container.GetContainerItemLink(bag, slot))
        end
    end
    return owned
end
ns.OwnedItems = OwnedItems

-- The numbers in an item link: the enchant, the gems, and whether it is embellished.
function ns.ReadLink(link)
    local fields = { strsplit(':', link:match('item:([^|]+)') or '') }
    local gems = {}
    for i = 3, 6 do
        local gem = tonumber(fields[i])
        if gem and gem > 0 then
            table.insert(gems, gem)
        end
    end
    local embellished = false
    for i = 14, 13 + (tonumber(fields[13]) or 0) do
        embellished = embellished or fields[i] == EMBELLISHED
    end
    local enchant = tonumber(fields[2])
    return { enchant = enchant and enchant > 0 and enchant or nil, gems = gems, embellished = embellished }
end

-- A link for an item you don't have, so that its tooltip shows the right version.
function ns.BuildLink(item)
    if not item.bonus then
        return 'item:' .. item.id
    end
    local _, count = item.bonus:gsub('%d+', '')
    return ('item:%d::::::::%d:%d:::%d:%s'):format(item.id, UnitLevel('player'), ns.SpecID() or 0, count, item.bonus)
end

-------------------------------------------------------------------------------
-- Is the one you own good enough?
-------------------------------------------------------------------------------

-- For any version of a listed item, yours or one that just dropped:
-- is its item level too low for the list, its level, and the level the list asks for.
-- Without a level to compare with, it is never too low.
function ns.TooLow(item, link)
    local level = C_Item.GetDetailedItemLevelInfo(link)
    -- Without bonus numbers the list doesn't say which version it means
    local target = item.bonus and C_Item.GetDetailedItemLevelInfo(ns.BuildLink(item))
    return level ~= nil and target ~= nil and level < target, level, target
end

-- Can this very item still reach the level, or do you need another one?
local function CanReach(item, link, target)
    if item.kind == 'crafted' then
        return true -- By recrafting
    end
    local mine = C_Item.GetItemUpgradeInfo(link)
    if not mine then
        return false
    elseif (mine.maxItemLevel or 0) > 0 then
        return mine.maxItemLevel >= target
    end
    -- The game doesn't always know the highest level. The same track goes equally far,
    -- but some drops are above the end of their track.
    local listed = C_Item.GetItemUpgradeInfo(ns.BuildLink(item))
    return listed ~= nil and mine.trackString ~= nil and mine.trackString == listed.trackString
        and (listed.currentLevel or 0) <= (mine.maxLevel or 0)
end

-- What you ticked off yourself, for this character: itemID -> the level that is enough for you
local function Accepted()
    local character = UnitGUID('player')
    local db = ns.db.characters
    db[character] = db[character] or {}
    db[character].accepted = db[character].accepted or {}
    return db[character].accepted
end

-- Ticks off an item that is too low, or takes the tick away again.
-- A better copy keeps the tick, a worse one doesn't.
function ns.SetAccepted(row, on)
    Accepted()[row.id] = on and row.level or nil
end

-- Takes the copy with the highest level out of the list. Of equal ones, the first.
local function TakeBest(links)
    local best, highest
    for i, link in ipairs(links or {}) do
        local level = C_Item.GetDetailedItemLevelInfo(link) or 0
        if not best or level > highest then
            best, highest = i, level
        end
    end
    return best and table.remove(links, best)
end

-------------------------------------------------------------------------------
-- Enchants
-------------------------------------------------------------------------------

local function Clean(text)
    text = text:gsub('|A.-|a', ''):gsub('|T.-|t', ''):gsub('|cn.-:(.-)|r', '%1')
    text = text:gsub('|c%x%x%x%x%x%x%x%x', ''):gsub('|r', '')
    return strtrim(text)
end

-- The name of the enchant, as the item's tooltip says it.
function ns.EnchantText(link)
    local data = C_TooltipInfo.GetHyperlink(link)
    for _, line in ipairs(data and data.lines or {}) do
        if line.type == Enum.TooltipDataLineType.ItemEnchantmentPermanent then
            local before, after = ENCHANTED_TOOLTIP_LINE:match('^(.-)%%s(.*)$')
            local text = Clean(line.leftText or '')
            if before and text:sub(1, #before) == before then
                text = text:sub(#before + 1, #text - #after)
            end
            return strtrim(text)
        end
    end
end

local function EnchantName(want)
    if want.name then
        return want.name
    end
    if want.enchantID then
        return ns.EnchantText(('item:%d:%d'):format(want.onItem, want.enchantID)) or ('Enchant ' .. want.enchantID)
    end
    return 'Enchant'
end

-- True only if it is certainly the same enchant.
local function SameEnchant(want, enchantID, text)
    if want.enchantID then
        return want.enchantID == enchantID
    end
    if not text then
        return false
    end
    local game = want.spell and C_Spell.GetSpellName(want.spell) or want.id and C_Item.GetItemInfo(want.id)
    return text == want.name or text == game or (game ~= nil and text == game:match(' %- (.+)$'))
end

-------------------------------------------------------------------------------
-- Rows
-------------------------------------------------------------------------------

-- One extra of an item: { state, text }
--   done      it is on the item
--   missing   you own the item, and this is not on it
--   other     you own the item, and something else is on it
--   later     you don't own the item yet
local function EnchantExtra(item, link, on)
    local want = item.enchants and item.enchants[1]
    if not want then
        return nil
    end
    local extra = { wants = item.enchants, text = EnchantName(want) }
    if not link then
        extra.state = 'later'
    elseif not on.enchant then
        extra.state = 'missing'
    else
        local text = ns.EnchantText(link)
        extra.state = 'other'
        for _, option in ipairs(item.enchants) do
            if SameEnchant(option, on.enchant, text) then
                extra.state, extra.text = 'done', EnchantName(option)
            end
        end
        extra.has = text
    end
    return extra
end

local function GemExtra(item, link, on)
    if not item.gems or #item.gems == 0 then
        return nil
    end
    local names, wants = {}, {}
    local free = link and CopyTable(on.gems) or {}
    for _, gem in ipairs(item.gems) do
        local name = C_Item.GetItemInfo(gem.id) or gem.name or ('Gem ' .. gem.id)
        table.insert(names, name)
        local found = false
        for i, have in ipairs(free) do
            -- The same gem has one ID for each quality, but only one name
            if have == gem.id or (C_Item.GetItemInfo(have) or have) == name then
                table.remove(free, i)
                found = true
                break
            end
        end
        if not found then
            table.insert(wants, { id = gem.id, name = name })
        end
    end
    local extra = { text = table.concat(names, ', '), wants = wants }
    if not link then
        extra.state = 'later'
    elseif #wants == 0 then
        extra.state = 'done'
    elseif #on.gems >= #item.gems then
        extra.state = 'other'
        extra.has = C_Item.GetItemInfo(free[1])
    else
        extra.state = 'missing'
        extra.text = wants[1].name
        extra.noSocket = C_Item.GetItemNumSockets(link) <= #on.gems
    end
    return extra
end

local function EmbellishmentExtra(item, link, on)
    local want = item.other and item.other[1]
    if not want then
        return nil
    end
    return {
        text = C_Item.GetItemInfo(want.id) or want.name or ('Item ' .. want.id),
        state = not link and 'later' or on.embellished and 'done' or 'missing',
        wants = item.other,
    }
end

-- Which kind of place an item comes from, and its name.
local function SetPlace(row, item)
    local found = ns.JournalPlace(item.catalystFrom or item.id)
    local text = item.source
    row.kind = item.kind
    if found then
        row.kind = item.kind or found.kind
        row.instance, row.boss = found.instance, found.boss
        text = row.kind == 'dungeon' and found.instance or found.boss or found.instance
        if item.catalystFrom then
            text = text .. ', then Catalyst'
        end
    end
    row.place = text or (row.kind == 'crafted' and 'Crafted') or 'Source unknown'
end

-- What a row still needs is in row.need:
--   get       you don't have it, or yours can't reach the level of the list
--   upgrade   yours is too low, but can be upgraded or recrafted
--   nil       nothing, it is good enough
-- row.tooLow is true for an item you own below the level of the list, row.target.
-- row.accepted is true instead if you ticked it off yourself. Then it needs nothing.
function ns.BuildRows()
    local list, title = ns.CurrentList()
    local owned = OwnedItems()
    local rows = {}
    for _, slot in ipairs(ns.SLOTS) do
        for _, item in ipairs(list) do
            if item.slot == slot.key then
                local row = { slot = slot.label, item = item, name = item.name }
                if item.unmatched then
                    row.unmatched, row.icon, row.place = true, UNKNOWN_ICON, 'Item not recognized'
                    row.need = 'get'
                else
                    row.id = item.id
                    -- Two rows with the same item need two of them
                    local link = TakeBest(owned[item.id])
                    local on = link and ns.ReadLink(link)
                    row.owned = link ~= nil
                    row.link = link or ns.BuildLink(item)
                    local name, _, quality = C_Item.GetItemInfo(row.link)
                    row.name = name or item.name or ('Item ' .. item.id)
                    row.quality = quality
                    row.icon = C_Item.GetItemIconByID(item.id) or UNKNOWN_ICON
                    row.tooLow, row.level, row.target = ns.TooLow(item, row.link)
                    if link and row.tooLow and row.level >= (Accepted()[item.id] or math.huge) then
                        row.tooLow, row.accepted = false, true
                    end
                    if not link then
                        row.need = 'get'
                    elseif row.tooLow then
                        row.need = CanReach(item, link, row.target) and 'upgrade' or 'get'
                    end
                    row.enchant = EnchantExtra(item, link, on)
                    row.gem = GemExtra(item, link, on)
                    row.embellishment = EmbellishmentExtra(item, link, on)
                    SetPlace(row, item)
                end
                table.insert(rows, row)
            end
        end
    end
    return rows, title
end

-------------------------------------------------------------------------------
-- To get
-------------------------------------------------------------------------------

function ns.AddNow(rows)
    local parts = {}
    for _, row in ipairs(rows) do
        for _, extra in ipairs({
            { row.enchant, 'enchant' },
            { row.gem, 'gem' },
            { row.embellishment, 'embellishment' },
        }) do
            if extra[1] and extra[1].state == 'missing' then
                table.insert(parts, row.slot:lower() .. ' ' .. extra[2])
            end
        end
    end
    return parts
end

-- The extras with this state, the same ones together: name, how many, for which slots
local function Extras(rows, state, embellishments)
    local lines, byName = {}, {}
    local function Add(row, name)
        local line = byName[name]
        if not line then
            line = { what = name, count = 0, slots = {}, extra = true }
            byName[name] = line
            table.insert(lines, line)
        end
        line.count = line.count + 1
        if line.slots[#line.slots] ~= row.slot then
            table.insert(line.slots, row.slot)
        end
    end
    for _, row in ipairs(rows) do
        local enchant, gem, embellishment = row.enchant, row.gem, row.embellishment
        -- Death Knight runes are not for sale
        if enchant and enchant.state == state and not enchant.wants[1].spell then
            Add(row, enchant.text)
        end
        if gem and gem.state == state then
            for _, want in ipairs(gem.wants) do
                Add(row, want.name)
            end
        end
        if embellishments and embellishment and embellishment.state == state then
            Add(row, embellishment.text)
        end
    end
    for _, line in ipairs(lines) do
        if line.count > 1 then
            line.what = line.what .. ' x' .. line.count
        end
        line.where = table.concat(line.slots, ', ')
    end
    return lines
end

-- Groups of lines: { title, note, lines = { { what, where, row } } }
function ns.ToGet(rows)
    local raids, groups = {}, {}
    local others = { upgrade = {}, dungeon = {}, crafted = {}, world = {}, unknown = {}, unmatched = {} }
    local missing = 0

    for _, row in ipairs(rows) do
        if row.need then
            missing = missing + 1
            local levels = row.tooLow and ('%d of %d'):format(row.level, row.target)
            local line = { what = row.name, where = row.place, row = row }
            if levels then
                line.where = levels .. '  ·  ' .. row.place
            end
            if row.need == 'upgrade' then
                line.where = row.kind == 'crafted' and levels .. ', recraft' or levels
                table.insert(others.upgrade, line)
            elseif row.unmatched then
                line.where = row.slot
                table.insert(others.unmatched, line)
            elseif row.kind == 'raid' then
                local title = row.instance or 'Raid'
                if not raids[title] then
                    raids[title] = { title = title, note = 'Raid', lines = {} }
                    table.insert(groups, raids[title])
                end
                table.insert(raids[title].lines, line)
            elseif row.kind == 'crafted' then
                local extra = row.embellishment
                line.where = extra and ('with ' .. extra.text) or 'no embellishment'
                table.insert(others.crafted, line)
            else
                table.insert(others[row.kind] or others.unknown, line)
            end
        end
    end

    local function Group(title, note, lines)
        if #lines > 0 then
            table.insert(groups, { title = title, note = note, lines = lines })
        end
    end
    Group('Upgrade', 'you own these', others.upgrade)
    Group('World bosses', nil, others.world)
    Group('Mythic+ dungeons', nil, others.dungeon)
    Group('Crafted', nil, others.crafted)
    Group('Other', nil, others.unknown)
    Group('Not recognized', nil, others.unmatched)
    for _, group in ipairs(groups) do
        local count = #group.lines == 1 and '1 item' or (#group.lines .. ' items')
        group.note = group.note and (group.note .. ', ' .. count) or count
    end
    Group('Buy now', 'for gear you own', Extras(rows, 'missing', true))
    -- Embellishments are part of the crafted items above
    Group('Buy later', 'when you have the item', Extras(rows, 'later', false))
    return groups, missing
end
