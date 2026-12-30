"""The marks on the rewards in the game's Great Vault window."""
from wow import Client, check, finish

CLOAK, HEAD_FROM = 268253, 268230  # On the Overall list; the head is made from HEAD_FROM
OTHER = 251132  # Only on the Mythic+ list

# The parts of Blizzard's window that BiSmith reads: cards with an ItemFrame that is given its
# item after Refresh, and the item's link by its number in the game's database
VAULT = r'''
rewards = {}
C_WeeklyRewards = { GetItemHyperlink = function(dbid) return rewards[dbid] end }
function loadVault()
    WeeklyRewardsFrame = CreateFrame("Frame")
    WeeklyRewardsFrame.Activities = {}
    function WeeklyRewardsFrame:Refresh() end
    for i = 1, 3 do
        local card = CreateFrame("Frame", nil, WeeklyRewardsFrame)
        card.hasRewards = true
        card.ItemFrame = CreateFrame("Button", nil, card)
        card.ItemFrame.Icon = card.ItemFrame:CreateTexture()
        function card.ItemFrame:SetDisplayedItem() self.displayedItemDBID = self.next end
        WeeklyRewardsFrame.Activities[i] = card
    end
end
function offer(i, item)
    local frame = WeeklyRewardsFrame.Activities[i].ItemFrame
    frame.next = "db" .. i
    rewards["db" .. i] = "|cffa335ee|Hitem:" .. item .. "::::::::90:254::::|h[x]|h|r"
    frame:SetDisplayedItem()
end
'''


def marks(client):
    """What is shown on each card's icon."""
    return [client.do(f'''
        for _, f in ipairs(frames) do
            if f.wanted and f.parent == WeeklyRewardsFrame.Activities[{i}].ItemFrame and f.shown then
                return f.wanted.shown and "wanted" or f.tick.shown and "owned" or "?"
            end
        end
        return "-"''') for i in (1, 2, 3)]


c = Client(VAULT)
g = c.g
g.loadVault()
g.fire("ADDON_LOADED", "Blizzard_WeeklyRewards")
g.offer(1, CLOAK)
g.offer(2, OTHER)
g.offer(3, HEAD_FROM)
check("items of the list are marked, a tier piece's base too", marks(c) == ["wanted", "-", "wanted"], marks(c))
c.do('ns.Choice().list = "mythicPlus" WeeklyRewardsFrame:Refresh()')
check("it follows the list you picked", marks(c)[:2] == ["-", "wanted"], marks(c))
c.do('ns.Choice().list = "overall" ns.Refresh()')
check("also when BiSmith changes it", marks(c)[:2] == ["wanted", "-"], marks(c))
g.bags[1] = f"item:{CLOAK}:mine"
c.do("WeeklyRewardsFrame:Refresh()")
check("one you already have as good gets the tick", marks(c)[0] == "owned", marks(c))
c.do('levelOf = function(l) return l:find("mine") and 280 or 300 end WeeklyRewardsFrame:Refresh()')
check("a better one than yours is still wanted", marks(c)[0] == "wanted", marks(c))
g.offer(1, OTHER)
check("a card that gets another item loses the mark", marks(c)[0] == "-", marks(c))
g.offer(1, CLOAK)
c.do("WeeklyRewardsFrame.Activities[1].hasRewards = false WeeklyRewardsFrame:Refresh()")
check("so does a card without rewards", marks(c)[0] == "-", marks(c))
c.do("WeeklyRewardsFrame.Activities[1].hasRewards = true WeeklyRewardsFrame:Refresh()")

g.SlashCmdList.BISMITH("options")
button = g.BiSmithOptions.vaultMarks
button.Fire(button, "OnClick", "LeftButton")
check("the marks can be turned off", g.BiSmithDB.vaultMarks is False and marks(c) == ["-", "-", "-"], marks(c))
button.Fire(button, "OnClick", "LeftButton")
check("and on again", marks(c) == ["wanted", "-", "wanted"], marks(c))

early = Client(VAULT + "loadVault()")
early.g.offer(1, CLOAK)
check("a vault another addon loaded first is marked too", marks(early)[0] == "wanted", marks(early))
check("no vault yet: nothing happens", Client().do("ns.UpdateVaultMarks() return true"))
finish()
