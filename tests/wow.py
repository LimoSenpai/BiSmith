"""A small simulated WoW client: enough of the API to load BiSmith and click around.

Based on tests/wow.py in the LimoUI workspace. Needs: pip install lupa
"""
from pathlib import Path

import lupa.lua51 as lupa

ROOT = Path(__file__).resolve().parent.parent

PRELUDE = r'''
frames, timers = {}, {}
local methods, templates = {}, {}
-- Methods that only change how things look. Anything else that is missing is an error.
local COSMETIC = {}
for name in ([[SetFrameLevel SetFrameStrata SetToplevel SetClampedToScreen EnableMouse SetMovable
    RegisterForDrag StartMoving StopMovingOrSizing SetAllPoints SetTexCoord SetHorizTile SetVertTile
    SetGradient SetDesaturated SetJustifyH SetWordWrap SetMultiLine SetAutoFocus SetFocus
    SetScrollChild SetVerticalScroll SetAtlas Raise SetAlpha SetInsertMode SetTimeVisible SetFadeDuration SetHighlightTexture]]):gmatch("%S+") do COSMETIC[name] = true end

local function newObject(kind, parent)
    local o = { kind = kind, parent = parent, shown = true, scripts = {}, w = 0, h = 0, points = {} }
    return setmetatable(o, { __index = function(_, k)
        if methods[k] then return methods[k] end
        if COSMETIC[k] then return function() end end
    end })
end
function methods:SetScript(n, f) self.scripts[n] = f end
function methods:GetScript(n) return self.scripts[n] end
function methods:HookScript(n, f)
    local old = self.scripts[n]
    self.scripts[n] = function(...) if old then old(...) end f(...) end
end
function methods:RegisterForClicks(...) self.clicks = table.concat({ ... }, " ") end
function methods:GetParent() return self.parent end
function methods:GetCenter() return 1000, 800 end
function methods:GetEffectiveScale() return self.scale or 0.5 end
function methods:Fire(n, ...) if self.scripts[n] then return self.scripts[n](self, ...) end end
function methods:Show() local was = self.shown; self.shown = true; if not was then self:Fire("OnShow") end end
function methods:Hide() local was = self.shown; self.shown = false; if was then self:Fire("OnHide") end end
function methods:SetShown(s) if s then self:Show() else self:Hide() end end
function methods:IsShown() return self.shown end
function methods:IsVisible() local f = self; while f do if not f.shown then return false end f = f.parent end return true end
function methods:SetText(t) self.text = t ~= nil and tostring(t) or nil end
function methods:GetUnboundedStringWidth() return #(self.text or "") * 7 end
function methods:SetFontObject(font) self.font = font end
function methods:LockHighlight() self.locked = true end
function methods:UnlockHighlight() self.locked = false end
function methods:SetNormalFontObject(font) self.normalFont = font end
function methods:GetText() return self.text end
function methods:SetTitle(t) self.title = t end
function methods:SetTextColor(r, g, b) assert(r and g and b); self.color = { r, g, b } end
function methods:SetVertexColor(r, g, b) assert(r and g and b); self.color = { r, g, b } end
function methods:SetColorTexture(r, g, b, a) assert(r and g and b); self.color = { r, g, b, a } end
function methods:SetTexture(t) self.texture = t end
function methods:SetSize(w, h) assert(w and h); self.w, self.h = w, h end
function methods:SetWidth(w) assert(w); self.w = w end
function methods:SetHeight(h) assert(h); self.h = h end
function methods:GetWidth() return self.w end
function methods:GetHeight() return self.h end
function methods:GetFrameLevel() return 1 end
function methods:ClearAllPoints() self.points = {} end
function methods:SetScale(s) self.scale = s end
function methods:GetPoint() local p, v = next(self.points); if p then return p, v[1], v[2], v[2], v[3] end end
function methods:SetPoint(p, ...) self.points[p] = { ... } end
function methods:GetLeft() return self.left or self.points.TOPLEFT[3] end
function methods:GetTop() return self.top or self.points.TOPLEFT[4] end
function methods:CreateTexture() return newObject("Texture", self) end
function methods:CreateFontString() return newObject("FontString", self) end
function methods:RegisterEvent(e) self.events = self.events or {}; self.events[e] = true end
function methods:UnregisterEvent(e) if self.events then self.events[e] = nil end end

function templates.ButtonFrameTemplate(f)
    for _, k in ipairs({ "NineSlice", "PortraitContainer", "TitleContainer", "CloseButton", "Inset" }) do
        f[k] = newObject("Frame", f)
    end
    f.Bg = newObject("Texture", f)
    f.TitleContainer.TitleText = newObject("FontString", f)
end
function templates.ScrollFrameTemplate(f) f.ScrollBar = newObject("Frame", f) end
function templates.InsetFrameTemplate(f) f.Bg, f.NineSlice = newObject("Texture", f), newObject("Frame", f) end
function templates.UIPanelButtonTemplate() end
function templates.UIPanelCloseButton() end
function templates.PanelTabButtonTemplate() end
function PanelTemplates_TabResize(tab) tab.w, tab.h = 80, 32 end
function PanelTemplates_DeselectTab() end
function CreateFrame(kind, name, parent, template)
    local f = newObject(kind, parent)
    if name then _G[name] = f end
    if template then assert(templates[template], template)(f) end
    frames[#frames + 1] = f
    return f
end
function ButtonFrameTemplate_HidePortrait() end
function ButtonFrameTemplate_HideButtonBar() end
UIParent = newObject("Frame"); UIParent.w, UIParent.h = 2133, 1200
function hooksecurefunc(object, name, after)
    local old = object[name]
    object[name] = function(...) old(...); after(...) end
end
GameTooltip = newObject("GameTooltip")
GameTooltip.shown = false
function GameTooltip:SetOwner(owner) self.lines, self.link, self.owner = {}, nil, owner; compare(0) end
function GameTooltip:GetOwner() return self.owner end
function GameTooltip:AddLine(t) table.insert(self.lines, t) end
function GameTooltip:SetHyperlink(l) self.link = l end
GameTooltip.w, GameTooltip.h = 370, 300
GameTooltip:HookScript("OnHide", function() compare(0) end)
-- The "Equipped" boxes. "worn" is how many the item gets: two for rings and trinkets.
worn, GameTooltip.shoppingTooltips = 1, {}
for i = 1, 2 do
    local tip = newObject("GameTooltip", GameTooltip)
    tip.shown, tip.w, tip.h = false, 400, 380
    tip.CompareHeader = newObject("Frame", tip); tip.CompareHeader.h = 20
    GameTooltip.shoppingTooltips[i] = tip
end
function compare(count)
    for i, tip in ipairs(GameTooltip.shoppingTooltips) do tip:SetShown(i <= count) end
end
TooltipComparisonManager = { AnchorShoppingTooltips = function()
    for _, tip in ipairs(GameTooltip.shoppingTooltips) do tip:ClearAllPoints(); tip:SetPoint("TOPRIGHT", GameTooltip, "TOPLEFT", 0, 0) end
end }
function GameTooltip_ShowCompareItem(tip)
    assert(tip == GameTooltip and tip.shown); compare(worn); TooltipComparisonManager:AnchorShoppingTooltips(worn > 0, worn > 1)
end
GameTooltip_Hide = function() GameTooltip:Hide() end
UISpecialFrames, SlashCmdList = {}, {}
Minimap = newObject("Frame"); Minimap.w, Minimap.h = 140, 140
cursor = { 0, 0 }
function GetCursorPosition() return unpack(cursor) end
SOUNDKIT = { RAID_WARNING = 8959, IG_MAINMENU_OPTION_CHECKBOX_ON = 856, UI_EPICLOOT_TOAST = 31578 }
function PlaySound(id) assert(id); if sounds then table.insert(sounds, id) end end
C_Timer = { After = function(_, f) timers[#timers + 1] = f end }
function runTimers(times)
    for _ = 1, times or 1 do local t = timers; timers = {}; for _, f in ipairs(t) do f() end end
end
function fire(event, ...)
    for _, f in ipairs(frames) do if f.events and f.events[event] then f:Fire("OnEvent", event, ...) end end
end
function CreateColor(r, g, b, a) return { r = r, g = g, b = b, a = a, GetRGB = function() return r, g, b end } end
strmatch = string.match
function securecallfunction(f, ...) return f(...) end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function strsplit(sep, s)
    local out, start = {}, 1
    while true do
        local i = s:find(sep, start, true)
        out[#out + 1] = s:sub(start, i and i - 1)
        if not i then return unpack(out) end
        start = i + 1
    end
end
function CopyTable(t) local c = {}; for k, v in pairs(t) do c[k] = type(v) == "table" and CopyTable(v) or v end; return c end
function geterrorhandler() return error end

-- The player: a Marksmanship Hunter
class, spec, combat = "HUNTER", 254, false
-- The game returns three values, and its own functions refuse arguments they don't know
function UnitClass() return "Hunter", class, 3 end
function UnitGUID() return "Player-1" end
level = 90
function UnitLevel() return level end
function GetMaxLevelForPlayerExpansion() return 90 end
function InCombatLockdown() return combat end
function IsModifiedClick() return modified or false end
function HandleModifiedItemClick(l) chatLink = l end
C_SpecializationInfo = { GetSpecialization = function() return spec and 1 end, GetSpecializationInfo = function() return spec end }
C_ClassColor = { GetClassColor = function(...)
    assert(select("#", ...) == 1 and ... == class, "GetClassColor takes only the class name")
    return CreateColor(0.67, 0.83, 0.45)
end }
ITEM_QUALITY_COLORS = { [4] = { r = 0.64, g = 0.21, b = 0.93 } }
INVSLOT_FIRST_EQUIPPED, INVSLOT_LAST_EQUIPPED, NUM_TOTAL_EQUIPPED_BAG_SLOTS = 1, 19, 5
Enum = { ItemClass = { Weapon = 2, Armor = 4 }, TooltipDataLineType = { ItemEnchantmentPermanent = 15 } }
ENCHANTED_TOOLTIP_LINE = "Enchanted: %s"

-- Items: names[id], what you wear and carry, and what each enchant number is called
names, equipped, bags, enchants, sockets, unknownItems, weapons = {}, {}, {}, {}, {}, {}, {}
-- Set numbers and equip slots, and where the player is
setIDs, equipLocs, instance, resting = {}, {}, nil, false
function IsResting() return resting end
function IsInInstance() return instance ~= nil, instance or "none" end
local function id(i) return tonumber(i) or tonumber(tostring(i):match("item:(%d+)")) end
C_Item = {
    GetItemInfo = function(i)
        local n, set = names[id(i)], setIDs[id(i)]
        if n or set then
            n = n or "Item"
            return n, "|Hitem:" .. id(i) .. "|h[" .. n .. "]|h", 4, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, set
        end
    end,
    RequestLoadItemDataByID = function() end,
    GetItemInfoInstant = function(i) return id(i), "", "", equipLocs[id(i)] or "", 1000 + id(i), weapons[id(i)] and 2 or 4, 0 end,
    GetItemIconByID = function(i) return 1000 + i end,
    GetDetailedItemLevelInfo = function(l) return levelOf and levelOf(l) or 344 end,
    GetItemUpgradeInfo = function(l) return upgradeOf and upgradeOf(l) end,
    GetItemNumSockets = function(l) return sockets[id(l)] or 1 end,
    DoesItemExistByID = function(i) return not unknownItems[i] end,
}
C_Spell = { GetSpellName = function() end }
C_TooltipInfo = { GetLootRollItem = function(r) return rolls[r] end, GetHyperlink = function(l)
    local name = enchants[tonumber(l:match("item:%d+:(%d+)"))]
    local lines = { { type = 0, leftText = "Item" } }
    if name then lines[2] = { type = 15, leftText = "|cff00ff00Enchanted: " .. name .. " |A:Tier3:17:17|a|r" } end
    return { lines = lines }
end }
function GetInventoryItemLink(_, slot) return equipped[slot] end
C_Container = { GetContainerNumSlots = function(b) return b == 0 and #bags or 0 end,
    GetContainerItemLink = function(_, s) return bags[s] end }

StaticPopupDialogs, CLOSE = {}, "Close"
function StaticPopup_Show(which, _, _, data) popup = { which = which, data = data } end

-- Menus: remembers the entries, so that a test can pick one
MenuResponse = { CloseAll = 2 }
MenuUtil = { CreateContextMenu = function(owner, build)
    menu = { titles = {}, radios = {}, buttons = {}, subs = {} }
    local function Level(into)
        return { CreateTitle = function(_, t) table.insert(menu.titles, t) end, CreateDivider = function() end,
            CreateCheckbox = function(_, label, isOn, pick) menu.checkbox = { label = label, isOn = isOn, pick = pick } end,
            CreateButton = function(_, label, pick)
                if pick then menu.buttons[label] = pick return end
                into.subs[label] = { radios = {}, subs = {} }
                return Level(into.subs[label])
            end,
            CreateRadio = function(_, label, isOn, pick) table.insert(into.radios, { label = label, isOn = isOn, pick = pick }) end }
    end
    build(owner, Level(menu))
end }

-- Encounter Journal: tiers -> instances -> loot. "calls" counts the reading.
journal = { tier = 1, difficulty = 14, class = 3, spec = 254, slot = 7, instance = nil, calls = 0, late = 0 }
local tiers = {
    { [true] = { { 10, "Old Raid" } }, [false] = {} },
    { [true] = { { 20, "The Venomous Abyss" } }, [false] = {} },
    { [true] = {}, [false] = { { 30, "Temple of Sethraliss" }, { 31, "Murder Row" } } },
}
local loot = { [20] = { { itemID = 268230, encounterID = 1 }, { itemID = 270175, encounterID = 2 } },
    [30] = { { itemID = 158366, encounterID = 3 } }, [31] = { { itemID = 251132, encounterID = 4 } }, [10] = {} }
function EJ_GetNumTiers() return #tiers end
function EJ_GetCurrentTier() return journal.tier end
function EJ_SelectTier(t) journal.tier = t end
function EJ_GetInstanceByIndex(i, isRaid) local x = tiers[journal.tier][isRaid][i]; if x then return x[1], x[2] end end
function EJ_SelectInstance(i) journal.instance = i end
function EJ_SelectEncounter(e) journal.encounter = e end
invalidDifficulty = {}
function EJ_IsValidInstanceDifficulty(d) assert(journal.instance); return not invalidDifficulty[d] end
-- Blizzard's window is loaded on demand. "opened" is what it was last asked to show.
C_AddOns = { LoadAddOn = function(name)
    assert(name == "Blizzard_EncounterJournal")
    EncounterJournal = CreateFrame("Frame"); EncounterJournal.shown = false
    function EncounterJournal_OpenJournal(difficulty, instance, encounter, section, creature, item, tier)
        assert(not combat, "blocked in combat")
        opened = { difficulty = difficulty, instance = instance, encounter = encounter, item = item, tier = tier }
        EncounterJournal:Show()
    end
end }
ERR_NOT_IN_COMBAT = "You can't do that while in combat"
UIErrorsFrame = { AddMessage = function(_, text) errorText = text end }
function EJ_GetDifficulty() return journal.difficulty end
function EJ_SetDifficulty(d) journal.difficulty = d end
function EJ_GetLootFilter() return journal.class, journal.spec end
function EJ_SetLootFilter(c, s) journal.class, journal.spec = c, s end
function EJ_GetNumLoot()
    journal.calls = journal.calls + 1
    if journal.late > 0 then journal.late = journal.late - 1; return 0 end
    return #loot[journal.instance]
end
function EJ_GetEncounterInfo(e) return ({ "Nek'zali", "Ula'tek", "Merektha", "Zaen" })[e] end
C_EncounterJournal = { GetSlotFilter = function() return journal.slot end, SetSlotFilter = function(s) journal.slot = s end,
    ResetSlotFilter = function() journal.slot = 15 end,
    GetLootInfoByIndex = function(i) return loot[journal.instance][i] end }

-- Item tooltips anywhere, loot messages and loot rolls
Enum.TooltipDataType = { Item = 0 }
TooltipDataProcessor = { AddTooltipPostCall = function(kind, f) assert(kind == 0); TooltipDataProcessor.item = f end }
LOOT_ITEM_SELF, LOOT_ITEM_PUSHED_SELF, LOOT_ITEM_BONUS_ROLL_SELF = "You receive loot: %s.", "You receive item: %s.", "You receive bonus loot: %s."
function methods:AddMessage(t) self.messages = self.messages or {}; table.insert(self.messages, t) end
function methods:IsForbidden() return self.forbidden or false end
printed, rolls, sounds = {}, {}, {}
function print(t) table.insert(printed, t) end
function globalNames() local t = {}; for k in pairs(_G) do t[k] = true end; return t end
'''

ELLESMERE = r'''
skinned = {}
local S = setmetatable({}, { __index = function(_, k) error("EUI has no " .. k) end })
for _, k in ipairs({ "Shell", "Panel", "Inset", "FadeNineSlice", "Button", "StateButtonLabel", "ScrollBar", "CloseButton", "Font", "White", "Tab", "SetTabSelection" }) do
    S[k] = function(frame) assert(frame, k); skinned[k] = (skinned[k] or 0) + 1 end
end
S.Font = function(text) assert(text.kind == "FontString"); text.font = "EUI"; skinned.Font = (skinned.Font or 0) + 1 end
accent = { 0, 1, 0.6 }
S.GetAccentColor = function() return unpack(accent) end
S.OnLooksChanged = function(f) looksChanged = f end
EllesmereUI = { RegisterSkin = function(name, f) skinName, skin = name, function() f(S) end end }
'''


class Client:
    """BiSmith, loaded in the order of its .toc file."""

    def __init__(self, setup="", ellesmere=False):
        self.lua = lupa.LuaRuntime(unpack_returned_tuples=True)
        self.lua.execute(PRELUDE)
        if ellesmere:
            self.lua.execute(ELLESMERE)
        self.lua.execute(setup)
        self.g = self.lua.globals()
        before = set(self.g.globalNames())
        self.ns = self.lua.table()
        run = self.lua.eval("function(s, n, ns) return assert(loadstring(s, '@' .. n))('BiSmith', ns) end")
        for line in (ROOT / "BiSmith.toc").read_text(encoding="utf8").splitlines():
            if line.strip() and not line.startswith("#"):
                run((ROOT / line).read_text(encoding="utf8"), line, self.ns)
        self.leaks = set(self.g.globalNames()) - before
        self.g.fire("ADDON_LOADED", "BiSmith")

    def do(self, code):
        """Runs Lua code that can use ns."""
        return self.lua.eval("function(s, ns) local f = assert(loadstring('local ns = ... ' .. s)); return f(ns) end")(code, self.ns)

    def open(self):
        self.g.SlashCmdList.BISMITH("")
        return self.ns.window


def plain(value):
    """A Lua table as Python lists and dicts."""
    if lupa.lua_type(value) != "table":
        return value
    keys = list(value.keys())
    if keys == list(range(1, len(keys) + 1)):
        return [plain(v) for v in value.values()]
    return {k: plain(v) for k, v in value.items()}


def check(label, ok, detail=""):
    print(("ok    " if ok else "FAIL  ") + label + (f"  [{detail}]" if not ok and detail != "" else ""))
    if not ok:
        check.failed = True


check.failed = False


def finish():
    raise SystemExit(1 if check.failed else 0)
