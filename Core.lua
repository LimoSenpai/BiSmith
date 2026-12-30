-- Saved data, events and the /bismith command.
local ADDON, ns = ...

local EVENTS = {
    'BAG_UPDATE_DELAYED',
    'PLAYER_EQUIPMENT_CHANGED',
    'PLAYER_SPECIALIZATION_CHANGED',
    'GET_ITEM_INFO_RECEIVED',
    'SOCKET_INFO_SUCCESS',
}

-- These come in bursts, so draw once for all of them.
local waiting = false
local function RefreshSoon()
    if waiting or not ns.IsOpen() then
        return
    end
    waiting = true
    C_Timer.After(0.1, function()
        waiting = false
        ns.Refresh()
    end)
end

local events = CreateFrame('Frame')
events:RegisterEvent('ADDON_LOADED')
events:RegisterEvent('PLAYER_LOGIN')
events:SetScript('OnEvent', function(self, event, name)
    if event == 'PLAYER_LOGIN' then
        ns.AnnounceNews()
    elseif event ~= 'ADDON_LOADED' then
        RefreshSoon()
    elseif name == ADDON then
        self:UnregisterEvent('ADDON_LOADED')
        local isNewUser = not BiSmithDB
        BiSmithDB = BiSmithDB or {}
        ns.db = BiSmithDB
        if isNewUser then
            ns.SkipNews()
        end
        ns.db.view = ns.db.view or 'slim'
        ns.db.characters = ns.db.characters or {}
        -- The angle is in degrees, counterclockwise from the right
        ns.db.minimap = ns.db.minimap or { shown = true, angle = 230 }
        if ns.db.tooltipLine == nil then
            ns.db.tooltipLine = true
        end
        if ns.db.dropAlerts == nil then
            ns.db.dropAlerts = true
        end
        if ns.db.vaultMarks == nil then
            ns.db.vaultMarks = true
        end
        if ns.db.matchEllesmereUI == nil then
            ns.db.matchEllesmereUI = true
        end
        if ns.db.setWarningOn == nil then
            ns.db.setWarningOn = false
        end
        ns.LoadLook()
        for _, other in ipairs(EVENTS) do
            self:RegisterEvent(other)
        end
        if ns.db.characterButton == nil then
            ns.db.characterButton = 'tab'
        end
        ns.CreateMinimapButton()
        ns.CreateBroker()
        ns.UpdateCharacterButton()
        ns.UpdateDropAlerts()
        ns.UpdateSetWarning()
        ns.HookVault()
    end
end)

-- Also called by the addon menu at the minimap
function BiSmith_Toggle()
    ns.Toggle()
end

SLASH_BISMITH1 = '/bismith'
SlashCmdList.BISMITH = function(text)
    local word = strtrim(text):lower()
    if word == 'options' then
        ns.ToggleOptions()
    elseif word == '4set' then
        ns.ReportSet()
    else
        ns.Toggle()
    end
end
