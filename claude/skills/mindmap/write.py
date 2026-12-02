#!/usr/bin/env python3
"""Replace the mind map of this Claude Code session with the outline on stdin.

The outline is kept as Markdown in ~/.cache/claude-mindmap, in a file named by
the Rex pane's block ID as the `mindmap` action in rex/init.lua names it, so the
page that action opens draws this session's map. Outside Rex there is one file
for all. Beside it, under the same name, is the script rex/mindmap.html loads:
a page opened from a file may load a script but not fetch a file.

    write.py < outline.md    write the map and print how many nodes it has
    write.py --path          print where the outline is kept
"""

import json
import os
import re
import sys

MAX_CHARS = 20000
NODE = re.compile(r"^\s*(#{1,6}|[-*+]|\d+[.)])\s+\S")


def path():
    block = os.environ.get("REX_BLOCK", "")
    name = re.sub(r"[^A-Za-z0-9-]", "", re.sub(r"^block:", "", block)) or "default"
    return os.path.join(os.path.expanduser("~"), ".cache", "claude-mindmap", name + ".md")


def main():
    target = path()
    if sys.argv[1:] == ["--path"]:
        print(target)
        return 0
    if sys.argv[1:]:
        print(__doc__, file=sys.stderr)
        return 2

    outline = sys.stdin.read()
    if len(outline) > MAX_CHARS:
        print(f"mindmap: the outline is over {MAX_CHARS} characters.", file=sys.stderr)
        return 1
    nodes = sum(1 for line in outline.split("\n") if NODE.match(line))
    if nodes == 0:
        print("mindmap: the outline has no headings or list items.", file=sys.stderr)
        return 1
    if not outline.endswith("\n"):
        outline += "\n"

    os.makedirs(os.path.dirname(target), exist_ok=True)
    for name, text in (
        (target, outline),
        (target[:-3] + ".js", "__mindmap(" + json.dumps(outline) + ")\n"),
    ):
        # Written beside and moved into place, so the page never loads half a file.
        with open(name + ".tmp", "w", encoding="utf-8") as f:
            f.write(text)
        os.replace(name + ".tmp", name)

    print(f"Mind map updated: {nodes} nodes.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
