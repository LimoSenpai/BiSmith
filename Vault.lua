-- Marks the items of your list in the game's Great Vault window:
--   "BiS" and a frame around the icon    one you still want
--   the tick from our window             you have a copy at least as good
-- "Your list" is the one picked in BiSmith's window, as for tooltips and drop alerts.
local _, ns = ...

local VAULT = 'Blizzard_WeeklyRewards' -- The game loads it when the window is first needed
local EDGE = 2

local marks = {} -- ItemFrame -> our mark on its icon. Nothing is written on the game's frames.
local hooked = false

local function MakeMark(itemFrame)
    local icon = itemFrame.Icon
    local mark = CreateFrame('Frame', nil, itemFrame)
    mark:SetAllPoints(icon)
    mark:SetFrameLevel(itemFrame:GetFrameLevel() + 1) -- Under what other addons lay over the card

    local wanted = CreateFrame('Frame', nil, mark)
    wanted:SetAllPoints()
    local edges = {}
    for i, side in ipairs({ { 'TOPLEFT', 'TOPRIGHT' }, { 'BOTTOMLEFT', 'BOTTOMRIGHT' },
        { 'TOPLEFT', 'BOTTOMLEFT' }, { 'TOPRIGHT', 'BOTTOMRIGHT' } }) do
        local edge = wanted:CreateTexture(nil, 'OVERLAY')
        edge:SetPoint(side[1])
        edge:SetPoint(side[2])
        if i <= 2 then
            edge:SetHeight(EDGE)
        else
            edge:SetWidth(EDGE)
        end
        edges[i] = edge
    end
    local back = wanted:CreateTexture(nil, 'OVERLAY', nil, 1)
    back:SetColorTexture(0, 0, 0, 0.85)
    local label = ns.UI.Text(wanted, 'GameFontHighlightSmall', 'CENTER')
    label:SetPoint('BOTTOM', 0, EDGE + 1)
    label:SetText('BiS')
    back:SetPoint('TOPLEFT', label, -3, 1)
    back:SetPoint('BOTTOMRIGHT', label, 3, -1)
    ns.WithAccent(function(r, g, b)
        for _, edge in ipairs(edges) do
            edge:SetColorTexture(r, g, b, 1)
        end
        label:SetTextColor(r, g, b)
    end)

    mark.wanted = wanted
    mark.tick = ns.UI.Tick(mark, icon, 14, 'BOTTOMRIGHT')
    return mark
end

-- 'wanted', 'owned', or nil for an item that is not on your list
local function State(card, itemFrame)
    local dbid = itemFrame.displayedItemDBID -- The reward the game shows on this card
    if not ns.db.vaultMarks or not card.hasRewards or not dbid then
        return nil
    end
    local link = C_WeeklyRewards.GetItemHyperlink(dbid)
    local id = link and tonumber(link:match('item:(%d+)'))
    if not id or not ns.ListedItem(id) then
        return nil
    end
    return ns.StillWants(id, link) and 'wanted' or 'owned'
end

local function Update(card)
    local itemFrame = card.ItemFrame
    if not itemFrame or not itemFrame.Icon then
        return
    end
    local state, mark = State(card, itemFrame), marks[itemFrame]
    if state and not mark then
        mark = MakeMark(itemFrame)
        marks[itemFrame] = mark
    end
    if mark then
        mark:SetShown(state ~= nil)
        mark.wanted:SetShown(state == 'wanted')
        mark.tick:SetShown(state == 'owned')
    end
end

function ns.UpdateVaultMarks()
    if hooked and ns.db then
        for _, card in ipairs(WeeklyRewardsFrame.Activities) do
            Update(card)
        end
    end
end

local function Hook()
    local vault = WeeklyRewardsFrame
    if hooked or not (vault and vault.Activities and vault.Refresh) then
        return
    end
    hooked = true
    hooksecurefunc(vault, 'Refresh', ns.UpdateVaultMarks)
    -- The game picks the item of a card once it has loaded, after Refresh
    for _, card in ipairs(vault.Activities) do
        local itemFrame = card.ItemFrame
        if itemFrame and itemFrame.SetDisplayedItem then
            hooksecurefunc(itemFrame, 'SetDisplayedItem', function()
                if ns.db then
                    Update(card)
                end
            end)
        end
    end
    ns.UpdateVaultMarks()
end

local events = CreateFrame('Frame')
events:RegisterEvent('ADDON_LOADED')
events:SetScript('OnEvent', function(_, _, name)
    if name == VAULT then
        Hook()
    end
end)

-- For Core, once the settings are loaded: the vault may be there already
ns.HookVault = Hook

-- Another list or a new tick counts for an open vault too
hooksecurefunc(ns, 'Refresh', ns.UpdateVaultMarks)
