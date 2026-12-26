-- Reads a list from pasted SimulationCraft text, such as the export of the
-- Simulationcraft addon:  head=,id=271492,enchant_id=1234,gem_id=240967,bonus_id=1/2
local _, ns = ...

local SLOTS = {
    head = 'HEAD', neck = 'NECK', shoulder = 'SHOULDER', shoulders = 'SHOULDER', back = 'BACK',
    chest = 'CHEST', wrist = 'WRIST', wrists = 'WRIST', hands = 'HANDS', waist = 'WAIST',
    legs = 'LEGS', feet = 'FEET', finger1 = 'FINGER', finger2 = 'FINGER', trinket1 = 'TRINKET',
    trinket2 = 'TRINKET', main_hand = 'MAINHAND', off_hand = 'OFFHAND',
}
local CLASSES = {
    deathknight = true, demonhunter = true, druid = true, evoker = true, hunter = true,
    mage = true, monk = true, paladin = true, priest = true, rogue = true, shaman = true,
    warlock = true, warrior = true,
}

-- SimulationCraft writes "Skulking Viper's Fangs" as skulking_vipers_fangs
local function Token(name)
    return (name:lower():gsub("[%s%-]+", '_'):gsub('[^%w_]', ''):gsub('_+', '_'))
end

-- Every item we can name: this class's lists and your own gear.
-- A name that belongs to two items is no match.
local function KnownNames()
    local known = {}
    local function Add(name, id)
        if name and id then
            local token = Token(name)
            known[token] = (known[token] == nil or known[token] == id) and id or false
        end
    end
    for _, guide in pairs(ns.Lists or {}) do
        for _, set in ipairs(guide.sets) do
            for _, kind in ipairs(ns.KINDS) do
                for _, item in ipairs(set[kind.key]) do
                    Add(item.name, item.id)
                end
            end
        end
    end
    for id in pairs(ns.OwnedItems()) do
        Add(C_Item.GetItemInfo(id), id)
    end
    return known
end

local function Numbers(text)
    local numbers = {}
    for number in (text or ''):gmatch('%d+') do
        table.insert(numbers, tonumber(number))
    end
    return numbers
end

-- Returns the list, or nil and what is wrong with the text.
function ns.ReadSimC(text)
    local list, known = {}, nil
    local _, class = UnitClass('player')
    for line in text:gmatch('[^\r\n]+') do
        line = strtrim(line)
        local key, rest = line:match('^([%w_]+)%s*=%s*(.*)$')
        key = key and key:lower()
        if key and CLASSES[key] and key ~= class:lower() then
            return nil, 'This text is for another class.'
        end
        local slot = key and SLOTS[key]
        if slot then
            local name, options = rest:match('^([^,]*),?(.*)$')
            local option = {}
            for k, v in options:gmatch('([%w_]+)=([^,]*)') do
                option[k] = v
            end
            name = strtrim(name)
            local id = tonumber(option.id)
            if id and not C_Item.DoesItemExistByID(id) then
                name = name ~= '' and name or ('Item ' .. id)
                id = nil
            elseif not id and name ~= '' and name ~= 'empty' then
                known = known or KnownNames()
                id = known[Token(name)] or nil
            end

            if id then
                local item = { slot = slot, id = id }
                local bonus = table.concat(Numbers(option.bonus_id), ':')
                item.bonus = bonus ~= '' and bonus or nil
                local enchant = tonumber(option.enchant_id)
                if enchant and enchant > 0 then
                    item.enchants = { { enchantID = enchant, onItem = id } }
                end
                for _, gem in ipairs(Numbers(option.gem_id)) do
                    if gem > 0 then
                        item.gems = item.gems or {}
                        table.insert(item.gems, { id = gem })
                    end
                end
                table.insert(list, item)
            elseif name ~= '' and name ~= 'empty' then
                table.insert(list, { slot = slot, name = name, unmatched = true })
            end
        end
    end
    if #list == 0 then
        return nil, 'No gear found in this text.'
    end

    -- The text doesn't say where items come from, but our own lists may.
    for _, item in ipairs(list) do
        for _, guide in pairs(ns.Lists or {}) do
            for _, set in ipairs(guide.sets) do
                for _, kind in ipairs(ns.KINDS) do
                    for _, listed in ipairs(set[kind.key]) do
                        -- A tier item can be made from many items, so its source stays open
                        if listed.id == item.id and not listed.catalystFrom and not item.source then
                            item.source, item.kind = listed.source, listed.kind
                        end
                    end
                end
            end
        end
    end
    return list
end
