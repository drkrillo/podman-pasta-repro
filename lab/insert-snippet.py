"""Insert a snippet into a named profile: before the site-specific include
(and the comment above it) if there is one, otherwise before the closing brace.

usage: insert-snippet.py PROFILE_FILE PROFILE_NAME SNIPPET_FILE
"""
import re
import sys

path, name, snippet_path = sys.argv[1:4]
lines = open(path).read().split("\n")
snippet = open(snippet_path).read().rstrip("\n").split("\n")

start = next(i for i, l in enumerate(lines) if re.match(rf"\s*profile\s+{re.escape(name)}\b", l))
depth = 0
for i in range(start, len(lines)):
    code = lines[i].split("#", 1)[0]
    depth += code.count("{") - code.count("}")
    if depth == 0 and "}" in code:
        end = i
        break
else:
    sys.exit(f"no closing brace for profile {name}")

local = next((i for i in range(start, end) if re.match(r"\s*include if exists <local/", lines[i])), None)
if local is None:
    at, block = end, [""] + snippet
else:
    at = local
    while at - 1 > start and lines[at - 1].strip().startswith("#"):
        at -= 1
    block = snippet + [""]

lines[at:at] = block
open(path, "w").write("\n".join(lines))
print(f"inserted {len(snippet)} lines at line {at + 1} of {path}")
