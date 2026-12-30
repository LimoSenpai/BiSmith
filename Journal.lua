-- Where items drop, from the game's own Encounter Journal.
--
-- The journal has one state (season, instance, filters) that Blizzard's window
-- shares. So this reads one instance at a time, puts everything back right after,
-- and does nothing while that window is open or you are in combat.
local _, ns = ...

local MYTHIC_RAID, MYTHIC_DUNGEON, KEYSTONE_DUNGEON = 16, 23, 8
local STEP, WAIT, MAX_TRIES = 0.05, 5, 4

local places = {} -- itemID -> { kind, tier, instanceID, instance, encounterID, boss }
local queue = nil -- The instances left to read
local running = false

function ns.JournalPlace(itemID)
    return places[itemID]
end

local function Blocked()
    return InCombatLockdown() or (EncounterJournal ~= nil and EncounterJournal:IsShown())
end

-- Runs read() and then puts the journal back the way it was.
local function KeepState(read)
    local tier, difficulty = EJ_GetCurrentTier(), EJ_GetDifficulty()
    local class, spec = EJ_GetLootFilter()
    local slot = C_EncounterJournal.GetSlotFilter()
    local ok, err = pcall(read)
    if tier then
        EJ_SelectTier(tier)
    end
    if EncounterJournal and EncounterJournal.instanceID then
        EJ_SelectInstance(EncounterJournal.instanceID)
        if EncounterJournal.encounterID then
            EJ_SelectEncounter(EncounterJournal.encounterID)
        end
    end
    if difficulty and difficulty > 0 then
        EJ_SetDifficulty(difficulty)
    end
    EJ_SetLootFilter(class or 0, spec or 0)
    if slot then
        C_EncounterJournal.SetSlotFilter(slot)
    end
    if not ok then
        geterrorhandler()(err)
    end
end

-- The last page of the journal is the Mythic+ season, the one before it the expansion.
local function ListInstances()
    local list, seen = {}, {}
    KeepState(function()
        local last = EJ_GetNumTiers()
        for tier = last, math.max(1, last - 1), -1 do
            EJ_SelectTier(tier)
            for _, isRaid in ipairs({ true, false }) do
                local index = 1
                local id, name = EJ_GetInstanceByIndex(index, isRaid)
                while id do
                    if not seen[id] then
                        seen[id] = true
                        table.insert(list, { id = id, name = name, tier = tier, isRaid = isRaid, tries = 0,
                            season = tier == last })
                    end
                    index = index + 1
                    id, name = EJ_GetInstanceByIndex(index, isRaid)
                end
            end
        end
    end)
    return list
end

ns.JournalBlocked, ns.JournalInstances = Blocked, ListInstances

-- What one loot specialization can get from an instance: { { id, encounterID, boss } }.
-- nil if the game has not loaded all of it yet. For the bonus roll page.
function ns.JournalLoot(instance, class, spec)
    local items, complete = {}, false
    KeepState(function()
        EJ_SelectTier(instance.tier)
        EJ_SelectInstance(instance.id)
        local difficulty = instance.isRaid and MYTHIC_RAID or MYTHIC_DUNGEON
        if EJ_IsValidInstanceDifficulty(difficulty) then
            EJ_SetDifficulty(difficulty)
        end
        EJ_SetLootFilter(class, spec)
        C_EncounterJournal.ResetSlotFilter()
        local count = EJ_GetNumLoot() or 0
        complete = count > 0
        for i = 1, count do
            local loot = C_EncounterJournal.GetLootInfoByIndex(i)
            if not loot or not loot.itemID then
                complete = false
            else
                table.insert(items, { id = loot.itemID, encounterID = loot.encounterID,
                    boss = loot.encounterID and EJ_GetEncounterInfo(loot.encounterID) or nil })
            end
        end
    end)
    return complete and items or nil, items
end

-- Returns false if the game has not loaded all of the loot yet.
local function ReadInstance(instance)
    local complete = true
    KeepState(function()
        EJ_SelectTier(instance.tier)
        EJ_SelectInstance(instance.id)
        local difficulty = instance.isRaid and MYTHIC_RAID or MYTHIC_DUNGEON
        if EJ_IsValidInstanceDifficulty(difficulty) then
            EJ_SetDifficulty(difficulty)
        end
        EJ_SetLootFilter(0, 0)
        C_EncounterJournal.ResetSlotFilter()
        local count = EJ_GetNumLoot() or 0
        complete = count > 0
        for i = 1, count do
            local loot = C_EncounterJournal.GetLootInfoByIndex(i)
            if not loot or not loot.itemID then
                complete = false
            elseif not places[loot.itemID] then
                places[loot.itemID] = {
                    kind = instance.isRaid and 'raid' or 'dungeon',
                    tier = instance.tier,
                    instanceID = instance.id,
                    instance = instance.name,
                    encounterID = loot.encounterID,
                    boss = loot.encounterID and EJ_GetEncounterInfo(loot.encounterID) or nil,
                }
            end
        end
    end)
    return complete
end

local function Step()
    if not ns.IsOpen() then
        running = false -- Goes on when the window opens again
        return
    end
    if Blocked() then
        C_Timer.After(WAIT, Step)
        return
    end
    if not queue then
        queue = ListInstances()
    end
    local instance = table.remove(queue, 1)
    if instance and not ReadInstance(instance) then
        instance.tries = instance.tries + 1
        if instance.tries < MAX_TRIES then
            table.insert(queue, instance)
        end
    end
    if #queue == 0 then
        ns.Refresh()
        return -- Done. 'running' stays true, so this happens once per session.
    end
    C_Timer.After(instance and instance.tries > 0 and 1 or STEP, Step)
end

function ns.ReadJournal()
    if not running then
        running = true
        C_Timer.After(STEP, Step)
    end
end

-------------------------------------------------------------------------------
-- Opening it for the player
-------------------------------------------------------------------------------

-- The highest difficulty the selected instance has. nil keeps the game's own choice,
-- for world bosses for example.
local function BestDifficulty(kind)
    for _, difficulty in ipairs(kind == 'raid' and { MYTHIC_RAID } or { KEYSTONE_DUNGEON, MYTHIC_DUNGEON }) do
        if EJ_IsValidInstanceDifficulty(difficulty) then
            return difficulty
        end
    end
end

-- Shows the boss that drops this item. Does nothing for items the journal does not have.
function ns.OpenJournal(itemID)
    local place = places[itemID]
    if not place then
        return
    end
    -- Addons may not open the game's windows during combat
    if InCombatLockdown() then
        UIErrorsFrame:AddMessage(ERR_NOT_IN_COMBAT, 1, 0.1, 0.1)
        return
    end
    if not EncounterJournal then
        C_AddOns.LoadAddOn('Blizzard_EncounterJournal')
    end
    if not EncounterJournal_OpenJournal then
        return
    end
    -- An old dungeon has its current loot only on the season's page
    EJ_SelectTier(place.tier)
    EJ_SelectInstance(place.instanceID)
    EncounterJournal_OpenJournal(
        BestDifficulty(place.kind),
        place.instanceID,
        place.encounterID,
        nil,
        nil,
        itemID,
        place.tier
    )
end
