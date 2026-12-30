"""When the "What's new" window announces itself. Its looks are not simulated."""
from wow import Client, check, finish, plain

SPY = "announced = {}"


def login(client):
    client.do("LimoUINews.Announce = function(_, name) table.insert(announced, name) end")
    client.g.fire("PLAYER_LOGIN")
    return plain(client.g.announced)


new = Client(SPY)
check("nothing is news on a first install", not login(new) and new.g.BiSmithDB.seenVersion == "v1.1.0")
old = Client(SPY + ' BiSmithDB = { view = "slim" }')
check("an update is announced", login(old) == ["BiSmith"], login(old))
seen = Client(SPY + ' BiSmithDB = { seenVersion = "v1.1.0" }')
check("but only once", not login(seen))
check("the notes are registered for the shared window", old.g.LimoUINews.addons.BiSmith.version == "v1.1.0")
before = Client(SPY + ' BiSmithDB = { seenVersion = "v1.0.0" }')
check("someone who saw 1.0.0 is told about the new one", login(before) == ["BiSmith"])
finish()
