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
local EMBELLISHED = 8960 -- The bonus number that every embellished item has

-- Each embellishment also adds its own bonus number to the item link. The same one for both
-- qualities. From the game data of patch 12.1.7; the ID is the item you craft with, where known.
-- The lists name an embellishment by that ID: tests/test_gear.py checks that all of them are here.
local EMBELLISHMENTS = {
    [12384] = { id = 240167, name = 'Arcanoweave Lining' },
    [12385] = { name = 'Sunfire Silk Lining' },
    [12685] = { name = 'Devouring Banding' },
    [12686] = { name = 'Blessed Pango Charm' },
    [12687] = { name = 'Primal Spore Binding' },
    [12692] = { name = 'Darkmoon Sigil: Rot' },
    [12693] = { name = 'Darkmoon Sigil: Hunt' },
    [12705] = { name = 'Darkmoon Sigil: Blood' },
    [12715] = { name = 'Lucky Keychain' },
    [12717] = { name = 'Kinetic Ankle Primers' },
    [12990] = { name = 'B1P, Scorcher of Souls' },
    [12991] = { name = 'M3DDY, Travel-Sized' },
    [13453] = { id = 251487, name = 'Prismatic Focusing Iris' },
    [13454] = { id = 251490, name = 'Stabilizing Gemstone Bandolier' },
    [13556] = { name = 'HU5H, Nonchalant Pup' },
    [13588] = { name = 'B0P, Curator of Booms' },
    [13640] = { name = 'Darkmoon Sigil: Void' },
    [13764] = { id = 270898, name = 'Snakeskin Lining' },
    [13767] = { id = 273068, name = 'Adorned Fang' },
    [13768] = { id = 273065, name = 'Polished Ammolite' },
    [13769] = { id = 273062, name = 'Coiled Snake-Eye' },
    [13771] = { id = 273059, name = "Hunter's Ritual Stone" },
}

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

-- The numbers in an item link: the enchant, the gems, whether it is embellished, and with what
-- (an entry of EMBELLISHMENTS, or nil if we don't know this one).
function ns.ReadLink(link)
    local fields = { strsplit(':', link:match('item:([^|]+)') or '') }
    local gems = {}
    for i = 3, 6 do
        local gem = tonumber(fields[i])
        if gem and gem > 0 then
            table.insert(gems, gem)
        end
    end
    local embellished, embellishment = false, nil
    for i = 14, 13 + (tonumber(fields[13]) or 0) do
        local bonus = tonumber(fields[i])
        embellishment = embellishment or EMBELLISHMENTS[bonus]
        embellished = embellished or bonus == EMBELLISHED or embellishment ~= nil
    end
    local enchant = tonumber(fields[2])
    return {
        enchant = enchant and enchant > 0 and enchant or nil,
        gems = gems,
        embellished = embellished,
        embellishment = embellishment,
    }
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
--   unsure    something is on it, but we can't tell if it is the right one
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

local function ItemName(item)
    return item.id and C_Item.GetItemInfo(item.id) or item.name
end

local function CanIdentify(id)
    for _, known in pairs(EMBELLISHMENTS) do
        if known.id == id then
            return true
        end
    end
    return false
end

local function EmbellishmentExtra(item, link, on)
    local want = item.other and item.other[1]
    if not want then
        return nil
    end
    local extra = { text = ItemName(want) or ('Item ' .. want.id), wants = item.other }
    if not link then
        extra.state = 'later'
    elseif not on.embellished then
        extra.state = 'missing'
    elseif on.embellishment and on.embellishment.id == want.id then
        extra.state = 'done'
    elseif not CanIdentify(want.id) then
        extra.state = 'unsure'
    else
        extra.state = 'other'
        extra.has = on.embellishment and ItemName(on.embellishment)
    end
    return extra
end

-- Which kind of place an item comes from, and its name.
local function SetPlace(row, item)
    row.dropID = item.catalystFrom or item.id -- What the boss drops
    local found = ns.JournalPlace(row.dropID)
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
                else
                    row.id = item.id
                    -- Two rows with the same item need two of them
                    local link = owned[item.id] and table.remove(owned[item.id], 1)
                    local on = link and ns.ReadLink(link)
                    row.owned = link ~= nil
                    row.link = link or ns.BuildLink(item)
                    local name, _, quality = C_Item.GetItemInfo(row.link)
                    row.name = name or item.name or ('Item ' .. item.id)
                    row.quality = quality
                    row.icon = C_Item.GetItemIconByID(item.id) or UNKNOWN_ICON
                    row.level = C_Item.GetDetailedItemLevelInfo(row.link)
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

local function ItemCount(count)
    return count == 1 and '1 item' or (count .. ' items')
end

-- The dungeon a row comes from. Before the journal is read there is only the guide's text,
-- such as "Catalyst from Murder Row" or "Murder Row + Catalyst".
local function DungeonOf(row)
    local source = row.item.source or ''
    local catalyst = row.item.catalystFrom ~= nil or source:find('Catalyst') ~= nil
    if row.instance then
        return row.instance, catalyst
    end
    local name = source:gsub('^Catalyst.- from%s*', ''):gsub('^Catalyst %S+ ', '')
    name = strtrim((name:gsub('%s*%+?%s*Catalyst$', ''):gsub(' with$', '')))
    return name ~= '' and name or 'Unknown dungeon', catalyst
end

-- A group for each dungeon, the one with the most items first.
local function DungeonGroups(items)
    local groups, byName = {}, {}
    for _, line in ipairs(items) do
        local name, catalyst = DungeonOf(line.row)
        local key = name:gsub('^The ', '') -- The guides write it both ways
        local group = byName[key]
        if not group then
            group = { title = name, page = 'dungeons', order = #groups, lines = {} }
            byName[key] = group
            table.insert(groups, group)
        end
        line.where = line.row.slot .. (catalyst and ', then Catalyst' or '')
        table.insert(group.lines, line)
    end
    table.sort(groups, function(a, b)
        if #a.lines ~= #b.lines then
            return #a.lines > #b.lines
        end
        return a.order < b.order
    end)
    if groups[1] then
        groups[1].note, groups[1].best = 'Run next', true
    end
    return groups
end

-- Groups of lines: { title, note, lines = { { what, where, row } } }
-- "page" is the part of "To get" it belongs to: dungeons, raids, or nil for the rest.
function ns.ToGet(rows)
    local raids, groups = {}, {}
    local others = { dungeon = {}, crafted = {}, world = {}, unknown = {}, unmatched = {} }
    local missing = 0

    for _, row in ipairs(rows) do
        if not row.owned then
            missing = missing + 1
            local line = { what = row.name, where = row.place, row = row }
            if row.unmatched then
                line.where = row.slot
                table.insert(others.unmatched, line)
            elseif row.kind == 'raid' then
                local title = row.instance or 'Raid'
                if not raids[title] then
                    raids[title] = { title = title, note = 'Raid', page = 'raids', lines = {} }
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

    local function Group(title, note, lines, page)
        if #lines > 0 then
            table.insert(groups, { title = title, note = note, lines = lines, page = page })
        end
    end
    Group('World bosses', nil, others.world, 'raids')
    for _, group in ipairs(DungeonGroups(others.dungeon)) do
        table.insert(groups, group)
    end
    Group('Crafted', nil, others.crafted)
    Group('Other', nil, others.unknown)
    Group('Not recognized', nil, others.unmatched)
    for _, group in ipairs(groups) do
        local count = ItemCount(#group.lines)
        group.note = group.note and (group.note .. ', ' .. count) or count
    end
    Group('Buy now', 'for gear you own', Extras(rows, 'missing', true))
    -- Embellishments are part of the crafted items above
    Group('Buy later', 'when you have the item', Extras(rows, 'later', false))
    return groups, missing
end
