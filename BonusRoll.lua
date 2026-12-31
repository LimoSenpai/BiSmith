-- Where a bonus roll has the best chance to give you something on your list.
--
-- A roll on a raid boss uses that boss's loot, a roll after a Mythic+ dungeon the whole
-- dungeon's, both cut down to your loot specialization. An item a roll gave you leaves
-- that pool. What is left is read from three places:
--   the Adventure Guide         everything the loot specialization can get there
--   the Voidcache item's tooltip  what a roll can still give, for the loot spec you have now
--   what BiSmith saw you roll, and what you ticked yourself
local _, ns = ...

local VOIDCORE = 3418
local CHECK_WAIT, MAX_CHECKS = 1, 8

-- Season 2. The Voidcache of each dungeon (by journal instance) and raid boss (by journal
-- encounter). A boss without one is worked out without its tooltip.
local DUNGEON_CACHES = {
    [1030] = 279624, -- Temple of Sethraliss
    [1041] = 279621, -- Kings' Rest
    [1202] = 279622, -- Ruby Life Pools
    [1304] = 279623, -- Murder Row
    [1309] = 279619, -- The Blinding Vale
    [1311] = 279620, -- Den of Nalorakk
    [1313] = 279625, -- Voidscar Arena
    [1322] = 279618, -- Altar of Fangs
}
local RAIDS = { [1317] = true, [1320] = true, [1324] = true }
local BOSS_CACHES = {
    [2849] = 274708, -- Nymrissa Wavecaller
    [2871] = 278288, -- Sszorak
    [2874] = 278283, -- Entombed Sentinels
    [2882] = 278287, -- Vashnik the Malignant
    [2883] = 278290, -- The Coiled Altar
    [2887] = 278289, -- The Twin Fangs
    [2888] = 278285, -- Nek'zali the Soulcoiler
    [2894] = 278286, -- The Lost Explorers
    [2895] = 278284, -- Ula'tek
}
-- On Mythic the last bosses give more than the end of the track
local LAST_BOSSES = { [2883] = true, [2895] = true }

-- "bonus" is the upgrade step a roll comes with, "context" asks the tooltip for that content
ns.RAID_ROLLS = {
    { id = 14, label = 'Normal', short = 'Normal', bonus = 12841, context = 93 },
    { id = 15, label = 'Heroic', short = 'Heroic', bonus = 12849, context = 95 },
    { id = 16, label = 'Mythic', short = 'Mythic', bonus = 12854, context = 96 },
}
local DUNGEON_ROLL = { id = 8, bonus = 12849, context = 190, keyLevel = 10 }

function ns.RaidRoll()
    for _, difficulty in ipairs(ns.RAID_ROLLS) do
        if difficulty.id == (ns.db.bonusDifficulty or 15) then
            return difficulty
        end
    end
    return ns.RAID_ROLLS[2]
end

-------------------------------------------------------------------------------
-- What you rolled
-------------------------------------------------------------------------------

-- Kept for each character and difficulty: itemID -> true
local function Rolled(key)
    local character = UnitGUID('player')
    local db = ns.db.characters
    db[character] = db[character] or {}
    db[character].rolled = db[character].rolled or {}
    db[character].rolled[key] = db[character].rolled[key] or {}
    return db[character].rolled[key]
end

function ns.IsRolled(key, itemID)
    return Rolled(key)[itemID] == true
end

function ns.SetRolled(key, itemID, on)
    Rolled(key)[itemID] = on or nil
end

-------------------------------------------------------------------------------
-- The Adventure Guide, one instance at a time
-------------------------------------------------------------------------------

local instances -- The season's dungeons and raids
local newSeason -- The game is in a season whose Voidcaches are not listed above
local loot = {} -- specID -> instanceID -> items
local queue, queued, reading = {}, {}, false

local function Step()
    if not ns.IsOpen() then
        reading = false
        return
    end
    if ns.JournalBlocked() then
        C_Timer.After(5, Step)
        return
    end
    local job = table.remove(queue, 1)
    if job then
        local items, partial = ns.JournalLoot(job.instance, job.class, job.spec)
        job.tries = job.tries + 1
        if not items and job.tries < 4 then
            table.insert(queue, job)
        else
            loot[job.spec] = loot[job.spec] or {}
            loot[job.spec][job.instance.id] = items or partial
        end
    end
    if #queue > 0 then
        C_Timer.After(0.05, Step)
    else
        reading = false
        ns.Refresh()
    end
end

-- The items, or nil after asking for them
local function Loot(instance, class, spec)
    local items = loot[spec] and loot[spec][instance.id]
    if not items then
        local key = spec .. ':' .. instance.id
        if not queued[key] then
            queued[key] = true
            table.insert(queue, { instance = instance, class = class, spec = spec, tries = 0 })
        end
        -- Also goes on with what was left when the window was closed
        if not reading then
            reading = true
            C_Timer.After(0.05, Step)
        end
    end
    return items
end

local function Instances()
    if not instances and not ns.JournalBlocked() then
        local found, dungeons, known = {}, 0, 0
        for _, instance in ipairs(ns.JournalInstances()) do
            if not instance.isRaid and instance.season then
                dungeons = dungeons + 1
                known = known + (DUNGEON_CACHES[instance.id] and 1 or 0)
            end
            if instance.isRaid and RAIDS[instance.id]
                or not instance.isRaid and instance.season and DUNGEON_CACHES[instance.id] then
                table.insert(found, instance)
            end
        end
        newSeason = dungeons > 0 and known == 0
        -- Last season's raids are still in the guide, but not what to roll on
        instances = newSeason and {} or #found > 0 and found or nil
    end
    return instances or {}
end

-------------------------------------------------------------------------------
-- The Voidcache tooltips
-------------------------------------------------------------------------------

local tooltips = {} -- key -> { lines, count, done, tries }
local waiting = false

local function Clean(text)
    text = text:gsub('|c%x%x%x%x%x%x%x%x', ''):gsub('|cn.-:', ''):gsub('|r', ''):gsub('|A.-|a', ''):gsub('|T.-|t', '')
    return (strtrim(text):gsub('^%-%s*', ''):gsub('^\226\128\162%s*', ''))
end

local function CheckSoon()
    if not waiting then
        waiting = true
        C_Timer.After(CHECK_WAIT, function()
            waiting = false
            ns.Refresh()
        end)
    end
end

-- The lines of a Voidcache tooltip as a set, or nil. The game fills the list in over a few
-- seconds, so it counts only once it names an item of the pool and two reads agree.
local function CacheNames(cacheID, roll, spec, pool)
    local key = cacheID .. ':' .. roll.id .. ':' .. spec
    local seen = tooltips[key] or { tries = 0 }
    tooltips[key] = seen
    if seen.done then
        return seen.lines
    end
    local ok, data = pcall(C_TooltipInfo.GetItemByID, cacheID, nil, roll.context, roll.keyLevel)
    local lines, count, named = {}, 0, false
    for _, line in ipairs(ok and data and data.lines or {}) do
        if line.leftText and not (issecretvalue and issecretvalue(line.leftText)) then
            lines[Clean(line.leftText)] = true
            count = count + 1
        end
    end
    for _, item in ipairs(pool) do
        local name = C_Item.GetItemInfo(item.id)
        named = named or (name ~= nil and lines[name] == true)
    end
    local now = GetTime()
    if named and count == seen.count and now - seen.at >= CHECK_WAIT / 2 then
        seen.lines, seen.done = lines, true
        return lines
    end
    if count ~= seen.count then
        seen.count, seen.at = count, now
    end
    seen.tries = seen.tries + 1
    if seen.tries < MAX_CHECKS then
        CheckSoon()
    end
end

-- The items of a pool that the tooltip no longer offers: itemID -> true. Nothing, if the
-- tooltip can't be read. An item whose name has not loaded counts as still there.
local function Gone(pool, cacheID, roll, spec)
    local names = cacheID and C_TooltipInfo.GetItemByID and CacheNames(cacheID, roll, spec, pool)
    local gone = {}
    if not names then
        return gone
    end
    for _, item in ipairs(pool) do
        local name = C_Item.GetItemInfo(item.id)
        if name and not names[name] then
            gone[item.id] = true
        end
    end
    return gone
end

-------------------------------------------------------------------------------
-- The ranking
-------------------------------------------------------------------------------

local function IsGear(itemID)
    local class = select(6, C_Item.GetItemInfoInstant(itemID))
    return class == Enum.ItemClass.Weapon or class == Enum.ItemClass.Armor
end

-- The item level a roll gives for this item
local function RollLevel(itemID, roll, spec, row, encounterID)
    local link = ('item:%d::::::::%d:%d:::1:%d'):format(itemID, UnitLevel('player'), spec, roll.bonus)
    local level = C_Item.GetDetailedItemLevelInfo(link)
    if roll.id == 16 and LAST_BOSSES[encounterID] and row.target then
        level = math.max(level or 0, row.target)
    end
    return level
end

local function HighestOwned(owned, itemID)
    local highest
    for _, link in ipairs(owned[itemID] or {}) do
        local level = C_Item.GetDetailedItemLevelInfo(link)
        if level and (not highest or level > highest) then
            highest = level
        end
    end
    return highest
end

-- What a roll would be for a row of your list: "new", or "yours is 305". nil: no use to you.
local function Use(row, itemID, level, owned)
    if row.accepted or row.achieved then
        return nil
    end
    -- A tier piece's base item counts as yours too, before the Catalyst
    local mine = row.owned and row.level or HighestOwned(owned, itemID)
    if not mine then
        return 'new'
    elseif level and mine < level then
        return 'yours is ' .. mine
    end
end

-- One boss or dungeon: the odds, and the list items behind them. "gone" are items the
-- tooltip has dropped. nil if nothing there is of use to you. One where you rolled it all
-- away stays, at 0%, so that a wrong tick can be taken off again.
local function Weigh(pool, rows, owned, roll, spec, gone)
    local left, wanted, items = 0, 0, {}
    local marked = Rolled(roll.id)
    local all = true -- Everything rolled starts the pool over
    for _, item in ipairs(pool) do
        all = all and (marked[item.id] or gone[item.id]) and true or false
    end
    for _, item in ipairs(pool) do
        local rolled = not all and (marked[item.id] or gone[item.id]) and true or false
        if not rolled then
            left = left + 1
        end
        for _, row in ipairs(rows) do
            if row.dropID == item.id and not row.unmatched then
                local use = Use(row, item.id, RollLevel(item.id, roll, spec, row, item.encounterID), owned)
                if use then
                    if not rolled then
                        wanted = wanted + 1
                    end
                    table.insert(items, {
                        row = row,
                        rolled = rolled,
                        note = rolled and 'already rolled' or use,
                        -- What the game itself has dropped can't be unticked
                        roll = not gone[item.id] and { key = roll.id, id = item.id } or nil,
                    })
                    break
                end
            end
        end
    end
    if #items == 0 then
        return nil
    end
    table.sort(items, function(a, b)
        return not a.rolled and b.rolled
    end)
    return { left = left, wanted = wanted, chance = left > 0 and wanted / left or 0, items = items }
end

-- Every boss and dungeon of one loot specialization that has something for you, and
-- whether all of it has been read
local function Sources(rows, owned, class, spec, readTooltips)
    local sources, complete = {}, true
    local raid = ns.RaidRoll()
    local function Add(title, page, kind, pool, roll, cacheID)
        local source = Weigh(pool, rows, owned, roll, spec, readTooltips and Gone(pool, cacheID, roll, spec) or {})
        if source then
            source.title, source.page, source.kind = title, page, kind
            source.percent = math.floor(source.chance * 100 + 0.5)
            table.insert(sources, source)
        end
    end
    for _, instance in ipairs(Instances()) do
        local items = Loot(instance, class, spec)
        local gear, bosses, order = {}, {}, {}
        for _, item in ipairs(items or {}) do
            if IsGear(item.id) then
                table.insert(gear, item)
                local boss = item.encounterID or 0
                if not bosses[boss] then
                    bosses[boss] = { name = item.boss or instance.name }
                    table.insert(order, boss)
                end
                table.insert(bosses[boss], item)
            end
        end
        complete = complete and items ~= nil
        if instance.isRaid then
            for _, boss in ipairs(order) do
                Add(bosses[boss].name, 'raids', raid.label .. ' raid', bosses[boss], raid, BOSS_CACHES[boss])
            end
        elseif #gear > 0 then
            Add(instance.name, 'dungeons', 'Mythic+ 10 or higher', gear, DUNGEON_ROLL, DUNGEON_CACHES[instance.id])
        end
    end
    table.sort(sources, function(a, b)
        if a.chance ~= b.chance then
            return a.chance > b.chance
        elseif a.wanted ~= b.wanted then
            return a.wanted > b.wanted
        end
        return a.title < b.title
    end)
    return sources, complete and #Instances() > 0
end

local function Specs()
    local Count = C_SpecializationInfo and C_SpecializationInfo.GetNumSpecializations or GetNumSpecializations
    local Info = C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo or GetSpecializationInfo
    local specs = {}
    for i = 1, Count and Count() or 0 do
        local id, name = Info(i)
        if id then
            table.insert(specs, { id = id, name = name })
        end
    end
    return specs
end

-- Everything the bonus roll page shows. rows: ns.BuildRows()
function ns.BonusRolls(rows)
    local class = select(3, UnitClass('player'))
    local chosen = GetLootSpecialization and GetLootSpecialization() or 0
    local spec = chosen > 0 and chosen or ns.SpecID()
    local currency = C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo(VOIDCORE)
    local data = { spec = 'none', cores = currency and currency.quantity, sources = {}, reading = false }
    if not spec then
        return data
    end
    local specs, owned = Specs(), ns.OwnedItems()
    for _, other in ipairs(specs) do
        if other.id == spec then
            data.spec = other.name
        end
    end
    local sources, complete = Sources(rows, owned, class, spec, true)
    if newSeason then
        data.newSeason = true
        return data
    end
    data.sources, data.reading = sources, not complete

    -- Would another loot specialization do better? Without tooltips: the game only
    -- has them for the one you have now.
    local best, hint = sources[1] and sources[1].chance or 0, nil
    for _, other in ipairs(specs) do
        if other.id ~= spec then
            local top = Sources(rows, owned, class, other.id, false)[1]
            if top and top.chance > best + 0.005 then
                best = top.chance
                hint = ('Loot spec %s would give %d%% at %s.'):format(other.name, top.percent, top.title)
            end
        end
    end
    data.hint = complete and hint or nil
    return data
end

-------------------------------------------------------------------------------
-- Watching your rolls
-------------------------------------------------------------------------------

local events = CreateFrame('Frame')
events:RegisterEvent('BONUS_ROLL_RESULT')
events:RegisterEvent('PLAYER_LOOT_SPEC_UPDATED')
events:RegisterEvent('CURRENCY_DISPLAY_UPDATE')
events:SetScript('OnEvent', function(_, event, kind, link)
    if event == 'BONUS_ROLL_RESULT' then
        tooltips = {} -- The pool has changed
        local id = kind == 'item' and link and not (issecretvalue and issecretvalue(link))
            and tonumber(link:match('item:(%d+)'))
        if id and ns.db then
            local _, _, difficulty = GetInstanceInfo()
            -- After a dungeon you may be back outside already
            local raid = difficulty == 14 or difficulty == 15 or difficulty == 16
            ns.SetRolled(raid and difficulty or DUNGEON_ROLL.id, id, true)
        end
    elseif event == 'CURRENCY_DISPLAY_UPDATE' and kind ~= VOIDCORE then
        return
    end
    if ns.db then
        ns.Refresh()
    end
end)
