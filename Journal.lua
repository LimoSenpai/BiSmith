-- Where items drop, from the game's own Encounter Journal.
--
-- The journal has one state (season, instance, filters) that Blizzard's window
-- shares. So this reads one instance at a time, puts everything back right after,
-- and does nothing while that window is open or you are in combat.
local _, ns = ...

local MYTHIC_RAID, MYTHIC_DUNGEON = 16, 23
local STEP, WAIT, MAX_TRIES = 0.05, 5, 4

local places = {} -- itemID -> { kind, instance, boss }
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
local function FindInstances()
    queue = {}
    local seen = {}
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
                        table.insert(queue, { id = id, name = name, tier = tier, isRaid = isRaid, tries = 0 })
                    end
                    index = index + 1
                    id, name = EJ_GetInstanceByIndex(index, isRaid)
                end
            end
        end
    end)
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
                    instance = instance.name,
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
        FindInstances()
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
