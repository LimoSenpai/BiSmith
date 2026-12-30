-- A banner and a sound when you enter a dungeon or raid, or get a ready check, without
-- the 4-piece bonus of this season's tier set. It stays quiet if you don't own 4 pieces.
local _, ns = ...

local NEEDED = 4
local WIDTH, HEIGHT = 640, 96
local ENTER_WAIT = 5 -- Seconds after a loading screen, until it is gone and the gear is known
local WHERE = { party = true, raid = true } -- Kinds of instances to warn in

-- The slots a tier set has pieces for, in the order they are named
local SLOTS = {
    { id = 1, label = 'Head', types = { INVTYPE_HEAD = true } },
    { id = 3, label = 'Shoulder', types = { INVTYPE_SHOULDER = true } },
    { id = 5, label = 'Chest', types = { INVTYPE_CHEST = true, INVTYPE_ROBE = true } },
    { id = 10, label = 'Hands', types = { INVTYPE_HAND = true } },
    { id = 7, label = 'Legs', types = { INVTYPE_LEGS = true } },
}

-------------------------------------------------------------------------------
-- Which pieces you have
-------------------------------------------------------------------------------

-- The tier pieces the lists know: what they make with the Catalyst in a tier slot. So a
-- new season's set comes with its lists.
local known
local function Known()
    if not known then
        local tierSlots = { HEAD = true, SHOULDER = true, CHEST = true, HANDS = true, LEGS = true }
        known = {}
        for _, guide in pairs(ns.Lists or {}) do
            for _, set in ipairs(guide.sets) do
                for _, kind in ipairs(ns.KINDS) do
                    for _, item in ipairs(set[kind.key]) do
                        if tierSlots[item.slot] and item.catalystFrom and item.catalystFrom ~= item.id then
                            known[item.id] = true
                        end
                    end
                end
            end
        end
    end
    return known
end

local function SetOf(item)
    return (select(16, C_Item.GetItemInfo(item)))
end

-- Whether an item is a piece of the set. The lists may not name every slot, so a piece
-- with the same set number as a known one counts too.
local function IsPiece(id)
    if Known()[id] then
        return true
    end
    local set = SetOf(id)
    if not set then
        return false
    end
    for other in pairs(Known()) do
        if SetOf(other) == set then
            return true
        end
    end
    return false
end

-- How many pieces you wear, and the slots where a piece is in your bags instead
function ns.SetPieces()
    local worn, inBags, carried = 0, {}, {}
    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local link = C_Container.GetContainerItemLink(bag, slot)
            local id = link and tonumber(link:match('item:(%d+)'))
            if id and IsPiece(id) then
                carried[select(4, C_Item.GetItemInfoInstant(id))] = true
            end
        end
    end
    for _, slot in ipairs(SLOTS) do
        local link = GetInventoryItemLink('player', slot.id)
        local id = link and tonumber(link:match('item:(%d+)'))
        if id and IsPiece(id) then
            worn = worn + 1
        else
            for kind in pairs(slot.types) do
                if carried[kind] then
                    table.insert(inBags, slot.label)
                    break
                end
            end
        end
    end
    return worn, inBags
end

-------------------------------------------------------------------------------
-- The banner
-------------------------------------------------------------------------------

local banner

-- A band that fades out to both sides
local function Band(parent, layer, y, height, r, g, b, a)
    for _, side in ipairs({ 'LEFT', 'RIGHT' }) do
        local part = parent:CreateTexture(nil, layer)
        part:SetColorTexture(1, 1, 1, 1)
        part:SetSize(WIDTH / 2, height)
        part:SetPoint('TOP' .. side, 0, y)
        local from, to = CreateColor(r, g, b, side == 'LEFT' and 0 or a), CreateColor(r, g, b, side == 'LEFT' and a or 0)
        part:SetGradient('HORIZONTAL', from, to)
    end
end

local function Build()
    banner = CreateFrame('Button', 'BiSmithSetWarning', UIParent)
    banner:Hide()
    banner:SetSize(WIDTH, HEIGHT)
    banner:SetFrameStrata('HIGH')
    banner:SetClampedToScreen(true)
    local place = ns.db.setWarningPlace
    if place then
        banner:SetPoint(place[1], UIParent, place[1], place[2], place[3])
    else
        banner:SetPoint('CENTER', 0, 130)
    end
    table.insert(UISpecialFrames, 'BiSmithSetWarning') -- Closes with Escape

    local yellow = ns.COLORS.missing
    Band(banner, 'BACKGROUND', 0, HEIGHT, 0, 0, 0, 0.85)
    Band(banner, 'BORDER', 0, 2, yellow[1], yellow[2], yellow[3], 1)
    Band(banner, 'BORDER', 2 - HEIGHT, 2, yellow[1], yellow[2], yellow[3], 1)

    local big = CreateFrame('Frame', nil, banner)
    big:SetScale(1.6)
    big:SetSize(WIDTH / 1.6, 30)
    big:SetPoint('TOP', 0, -12)
    banner.title = big:CreateFontString(nil, 'OVERLAY', 'GameFontNormalHuge')
    banner.title:SetPoint('CENTER')
    ns.Style('text', banner.title)
    banner.title:SetTextColor(yellow[1], yellow[2], yellow[3])

    banner.detail = banner:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
    banner.detail:SetPoint('BOTTOM', 0, 18)
    ns.Style('text', banner.detail)

    -- Where the background is still dark, not at the faded end
    local close = CreateFrame('Button', nil, banner, 'UIPanelCloseButton')
    close:SetPoint('TOPRIGHT', -90, -6)
    close:SetScript('OnClick', function()
        banner:Hide()
    end)
    ns.Style('closes', close)
    banner.close = close

    banner:RegisterForClicks('RightButtonUp')
    banner:SetScript('OnClick', function()
        banner:Hide()
    end)
    banner:SetMovable(true)
    banner:RegisterForDrag('LeftButton')
    banner:SetScript('OnDragStart', banner.StartMoving)
    banner:SetScript('OnDragStop', function()
        banner:StopMovingOrSizing()
        local point, _, _, x, y = banner:GetPoint()
        ns.db.setWarningPlace = { point, x, y }
    end)
end

local function Fill(worn, inBags)
    banner.title:SetText(('NO 4-SET (%d/%d)'):format(worn, NEEDED))
    banner.detail:SetText(('In your bags: %s  ·  right-click to hide'):format(table.concat(inBags, ', ')))
end

local function Hide()
    if banner then
        banner:Hide()
    end
end

-- Shows the banner if you have the pieces but don't wear them.
-- Returns how many you wear and own.
function ns.CheckSet()
    local worn, inBags = ns.SetPieces()
    local owned = worn + #inBags
    if worn >= NEEDED or owned < NEEDED then
        Hide()
    elseif not InCombatLockdown() then
        if not banner then
            Build()
        end
        Fill(worn, inBags)
        banner:Show()
        PlaySound(SOUNDKIT.RAID_WARNING, 'Master') -- Also with sound effects off
    end
    return worn, owned
end

-- For /bismith 4set
function ns.ReportSet()
    local worn, owned = ns.CheckSet()
    local text
    if worn >= NEEDED then
        text = 'your 4-set is on.'
    elseif owned < NEEDED then
        text = ('you own %d of the %d tier pieces for the set, so there is no warning yet.'):format(owned, NEEDED)
    else
        text = ('you are wearing %d of %d tier pieces.'):format(worn, NEEDED)
    end
    print('|cffffc247BiSmith:|r ' .. text)
end

-------------------------------------------------------------------------------
-- When
-------------------------------------------------------------------------------

local function InWarnedInstance()
    local inside, kind = IsInInstance()
    return inside and WHERE[kind] or false
end

local events = CreateFrame('Frame')
events:SetScript('OnEvent', function(_, event)
    if event == 'PLAYER_ENTERING_WORLD' then
        if not InWarnedInstance() then
            Hide()
            return
        end
        C_Timer.After(ENTER_WAIT, function()
            if ns.db.setWarning and InWarnedInstance() then
                ns.CheckSet()
            end
        end)
    elseif event == 'READY_CHECK' then
        ns.CheckSet()
    elseif event == 'PLAYER_REGEN_DISABLED' then
        Hide() -- Never in a fight
    elseif banner and banner:IsShown() then -- Gear changed: update it, without the sound
        local worn, inBags = ns.SetPieces()
        if worn >= NEEDED or worn + #inBags < NEEDED then
            Hide()
        else
            Fill(worn, inBags)
        end
    end
end)

function ns.UpdateSetWarning()
    for _, event in ipairs({ 'PLAYER_ENTERING_WORLD', 'READY_CHECK', 'PLAYER_REGEN_DISABLED', 'PLAYER_EQUIPMENT_CHANGED' }) do
        if ns.db.setWarning then
            events:RegisterEvent(event)
        else
            events:UnregisterEvent(event)
        end
    end
    if not ns.db.setWarning then
        Hide()
    else
        for id in pairs(Known()) do
            C_Item.RequestLoadItemDataByID(id) -- So that their set number is there later
        end
    end
end
