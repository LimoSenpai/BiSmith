"""The file for players: "git archive" of the last commit, so commit before you run this."""
import io
import re
import subprocess
import zipfile
from pathlib import Path

from wow import check, finish

ROOT = Path(__file__).resolve().parent.parent
data = subprocess.run(["git", "archive", "--format=zip", "--prefix=BiSmith/", "HEAD"], cwd=ROOT, check=True, capture_output=True).stdout
package = zipfile.ZipFile(io.BytesIO(data))
files = {n for n in package.namelist() if not n.endswith("/")}
toc = package.read("BiSmith/BiSmith.toc").decode()
fields = dict(re.findall(r"^## ([^:]+): (.*?)\r?$", toc, re.M))
loaded = {"BiSmith/" + l.strip() for l in toc.splitlines() if l.strip() and not l.startswith("#")}

check("everything is in the BiSmith folder", all(n.startswith("BiSmith/") for n in files))
check("every file the addon loads is in it", loaded <= files, loaded - files)
check("every Lua file in it is loaded", {n for n in files if n.endswith(".lua")} == loaded)
rest = {n[8:] for n in files - loaded if not n.startswith("BiSmith/Media/")}
check("nothing else but the icon and the texts", rest == {"BiSmith.toc", "icon.tga", "LICENSE", "CREDITS.txt", "CHANGELOG.md"}, rest)
art = {a.replace("\\", "/") for n in loaded for a in re.findall(r"MEDIA \.\. '([^']+\.\w+)'", package.read(n).decode())}
check("every picture the code names is in it", art and all("BiSmith/Media/" + a in files for a in art), art)
check("the category is spelled like in the other addons", fields["Category"] == fields["Category-enUS"] == "LimoUI Suit")
check("the version is in the changelog", fields["Version"] in package.read("BiSmith/CHANGELOG.md").decode())
check("the credits name and link Icy Veins", "https://www.icy-veins.com" in package.read("BiSmith/CREDITS.txt").decode())
finish()
