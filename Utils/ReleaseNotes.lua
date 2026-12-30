-- The release notes of BiSmith. LimoUINews.lua has the window, which the LimoUI
-- addons share. Nothing in it scrolls, so keep the titles to a few words.
local _, ns = ...

local CURRENT_VERSION = 'v1.1.0'
local ICONS = 'Interface\\Icons\\'

-- The newest version first. In each, put what matters most at the top.
--   group: 'new', 'improved', 'fixed' or 'more'
--   id:    'news.<id>' is the title and 'news.<id>.text' the details, below
local RELEASES = {
    {
        version = 'v1.1.0',
        { group = 'new', id = 'bonus', icon = ICONS .. 'INV_Misc_Dice_01' },
        { group = 'new', id = 'vault', icon = ICONS .. 'INV_Misc_Coin_01' },
        { group = 'new', id = 'limoui', icon = ICONS .. 'INV_Misc_Gear_01' },
        { group = 'new', id = 'broker', icon = ns.MEDIA .. 'minimap.tga' },
        { group = 'improved', id = 'readable', icon = ICONS .. 'INV_Misc_Map_01' },
        { group = 'improved', id = 'slots', icon = ICONS .. 'INV_Misc_Bag_10' },
    },
    {
        version = 'v1.0.0',
        { group = 'new', id = 'lists', icon = ICONS .. 'INV_Misc_Note_01' },
        { group = 'new', id = 'toget', icon = ICONS .. 'INV_Misc_Map_01' },
        { group = 'new', id = 'missing', icon = ICONS .. 'INV_Misc_Gem_01' },
        { group = 'new', id = 'drops', icon = ICONS .. 'INV_Misc_Bag_10' },
        { group = 'new', id = 'open', icon = ns.MEDIA .. 'minimap.tga' },
        { group = 'more', id = 'looks', icon = ICONS .. 'INV_Misc_Gear_01' },
    },
}

local TEXTS = {
    ['news.title'] = "What's new in BiSmith %s",
    ['news.title.all'] = "What's new",
    ['news.older'] = 'Older notes',
    ['news.newer'] = 'Newer notes',
    ['news.new'] = 'New',
    ['news.improved'] = 'Improved',
    ['news.fixed'] = 'Fixed',
    ['news.more'] = 'Also',
    ['news.bonus'] = 'Bonus roll tab',
    ['news.bonus.text'] = 'Under To get, every raid boss and Mythic+ dungeon is ordered by the chance that one roll gives you something on your list.',
    ['news.vault'] = 'Great Vault marks',
    ['news.vault.text'] = 'Rewards on your list say "BiS", or get a tick if you have a copy that is as good. You can turn it off in the options.',
    ['news.limoui'] = 'Options in LimoUI',
    ['news.limoui.text'] = 'With LimoUI installed, the options of BiSmith are a page in its window. Without it nothing changes.',
    ['news.broker'] = 'Data bar entry',
    ['news.broker.text'] = 'Add BiSmith to EllesmereUI DataBars from its Plugin list, or to another data broker display.',
    ['news.readable'] = 'Easier "To get"',
    ['news.readable.text'] = 'A header for each raid, dungeon or boss, items in columns with their icon, and a new Icons layout that you can pick for each page.',
    ['news.slots'] = 'Slot on every line',
    ['news.slots.text'] = 'Every item under To get says which slot it is for.',
    ['news.lists'] = 'Your best-in-slot list',
    ['news.lists.text'] = 'Ready-made lists for every spec, picked from the Icy Veins guides, or import your own as SimulationCraft text. Three views show what you already own.',
    ['news.toget'] = 'Where to get it',
    ['news.toget.text'] = 'To get shows where the missing items come from and which dungeon to run next. Click an item to see its boss in the Adventure Guide.',
    ['news.missing'] = 'Enchants and gems',
    ['news.missing.text'] = 'Missing enchants, empty sockets and embellishments are shown. You can choose your own enchant or gem for a slot.',
    ['news.drops'] = 'Drop alerts and tooltips',
    ['news.drops.text'] = 'Items from your list say "BiS for you" in their tooltip, and an alert tells you when one drops or can be rolled for.',
    ['news.open'] = 'Buttons to open it',
    ['news.open.text'] = 'Type /bismith, click the minimap button, or use the button on the character window.',
    ['news.looks'] = 'With or without EllesmereUI',
    ['news.looks.text'] = 'BiSmith matches EllesmereUI if you use it, and you can turn that off in the options.',
}

local function IsNewer(version, than)
    local a, b = version:gmatch('%d+'), than:gmatch('%d+')
    for _ = 1, 3 do
        local x, y = tonumber(a()) or 0, tonumber(b()) or 0
        if x ~= y then
            return x > y
        end
    end
    return false
end

local function MarkSeen()
    ns.db.seenVersion = CURRENT_VERSION
end

LimoUINews:Register({
    name = 'BiSmith',
    version = CURRENT_VERSION,
    releases = RELEASES,
    text = function(key)
        return TEXTS[key] or key
    end,
    markSeen = MarkSeen,
    skin = function(window)
        ns.SkinNews(window)
    end,
})

-- Nothing is news to someone who is new to the addon
ns.SkipNews = MarkSeen

function ns.AnnounceNews()
    if not ns.db.seenVersion or IsNewer(RELEASES[1].version, ns.db.seenVersion) then
        LimoUINews:Announce('BiSmith')
    end
end

function ns.ToggleNews()
    if LimoUINews:IsShowing('BiSmith') then
        LimoUINews:Hide()
    else
        LimoUINews:Show('BiSmith')
    end
end
