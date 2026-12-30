-- Outside the window: a "BiS for you" line in item tooltips, and a message when an
-- item from your list drops. "Your list" is the one picked in the window.
local _, ns = ...

local TRIES, WAIT = 5, 0.5 -- For a roll whose item is still loading

-- The game hides some values from addons in fights, Mythic+ and PvP. Those can't be used.
local function Readable(value)
    return value ~= nil and not (issecretvalue and issecretvalue(value))
end

-- The entry in your list for this item, and the name of the list. Also finds the item
-- that a tier piece is made from.
local function ListedItem(itemID)
    local list, title = ns.CurrentList()
    local source
    for _, item in ipairs(list) do
        if item.id == itemID then
            return item, title
        elseif item.catalystFrom == itemID then
            source = source or item
        end
    end
    return source, title
end

-- Whether you still want this item: it is on your list, and you have no copy that is good
-- enough. That is one you ticked off, or, for a drop that is not yours yet, one that is
-- at least as good as the drop.
local function StillWants(itemID, link)
    local wanted, ids = 0, { [itemID] = true }
    for _, item in ipairs((ns.CurrentList())) do
        if item.id == itemID or item.catalystFrom == itemID then
            wanted = wanted + 1
            ids[item.id] = true
        end
    end
    local level, owned = link and C_Item.GetDetailedItemLevelInfo(link), ns.OwnedItems()
    for id in pairs(ids) do
        for _, have in ipairs(owned[id] or {}) do
            local haveLevel = C_Item.GetDetailedItemLevelInfo(have)
            if ns.IsAccepted(id, haveLevel) or (level and haveLevel and haveLevel >= level) then
                wanted = wanted - 1
            end
        end
    end
    return wanted > 0
end

ns.ListedItem, ns.StillWants = ListedItem, StillWants -- For the Great Vault

-------------------------------------------------------------------------------
-- Tooltips
-------------------------------------------------------------------------------

-- Runs before the game sizes and shows the tooltip, so the line never makes it move.
TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
    if not ns.db or not ns.db.tooltipLine or tooltip:IsForbidden() or not Readable(data.id) then
        return
    end
    -- In our own window every item is from the list
    if tooltip == GameTooltip and ns.IsRowTooltip() then
        return
    end
    local item, title = ListedItem(data.id)
    if item then
        local text = item.id == data.id and 'BiS for you' or 'BiS for you after the Catalyst'
        tooltip:AddLine(('%s (%s)'):format(text, title), ns.Accent())
    end
end)

-------------------------------------------------------------------------------
-- Drops
-------------------------------------------------------------------------------

-- The game's own raid warnings can hold hidden boss messages, and an addon that adds to
-- them can break those. So this is a line of text of our own.
local messages = CreateFrame('MessageFrame', nil, UIParent)
messages:SetSize(800, 60)
messages:SetPoint('TOP', 0, -220)
messages:SetFrameStrata('HIGH')
messages:SetFontObject('GameFontNormalHuge')
messages:SetJustifyH('CENTER')
messages:SetInsertMode('TOP')
messages:SetTimeVisible(6)
messages:SetFadeDuration(2)

local function Announce(before, link, after, itemID)
    local item, title = ListedItem(itemID)
    if item.id ~= itemID then
        after = after .. ' It becomes your BiS item with the Catalyst.'
    end
    messages:AddMessage(before .. link, 1, 1, 1)
    print(('|cffffc247BiSmith:|r %s%s%s (%s list)'):format(before, link, after, title))
    PlaySound(SOUNDKIT.UI_EPICLOOT_TOAST)
end

local function OnRoll(rollID, tries)
    local data = C_TooltipInfo.GetLootRollItem(rollID)
    if not data or not Readable(data.id) or not Readable(data.hyperlink) then
        if tries > 1 then
            C_Timer.After(WAIT, function()
                OnRoll(rollID, tries - 1)
            end)
        end
        return
    end
    if StillWants(data.id, data.hyperlink) then
        local _, link = C_Item.GetItemInfo(data.hyperlink)
        Announce('BiS drop, roll now: ', link or data.hyperlink, '.', data.id)
    end
end

-- "You receive loot: %s." up to the item, in the language of the game. Messages about
-- others start with their name.
local OWN_LOOT = {}
for _, message in ipairs({ LOOT_ITEM_SELF, LOOT_ITEM_PUSHED_SELF, LOOT_ITEM_BONUS_ROLL_SELF }) do
    local start = message:match('^(.-)%%')
    if start and start ~= '' then
        table.insert(OWN_LOOT, start)
    end
end

local function OnLootMessage(text)
    if not Readable(text) then
        return
    end
    for _, start in ipairs(OWN_LOOT) do
        if text:sub(1, #start) == start then
            local link = text:match('|c.-|Hitem:.-|h.-|h|r') or text:match('|Hitem:.-|h.-|h')
            local id = link and tonumber(link:match('item:(%d+)'))
            if id and StillWants(id) then
                Announce('You got a BiS item: ', link, '.', id)
            end
            return
        end
    end
end

local events = CreateFrame('Frame')
events:SetScript('OnEvent', function(_, event, value)
    if event == 'START_LOOT_ROLL' then
        OnRoll(value, TRIES)
    else
        OnLootMessage(value)
    end
end)

function ns.UpdateDropAlerts()
    for _, event in ipairs({ 'START_LOOT_ROLL', 'CHAT_MSG_LOOT' }) do
        if ns.db.dropAlerts then
            events:RegisterEvent(event)
        else
            events:UnregisterEvent(event)
        end
    end
end
