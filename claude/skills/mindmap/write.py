#!/usr/bin/env python3
"""Replace the mind map of this Claude Code session with the outline on stdin.

The outline is kept as Markdown in ~/.cache/claude-mindmap, in a file named by
the Rex pane's block ID, so each pane's session has its own map. Outside Rex
there is one file for all. Beside it, under the same name, is the script
mindmap.html loads: a page opened from a file may load a script but not fetch
a file.

The first map of a session also opens mindmap.html in the browser. Later ones
do not, since the open page draws them by itself and a second tab would only
be in the way.

    write.py < outline.md           write the map and print how many nodes it has
    write.py --open < outline.md    the same, and open the page again
    write.py --open                 open the page of the map as it is
    write.py --path                 print where the outline is kept
"""

import json
import os
import re
import subprocess
import sys

MAX_CHARS = 20000
NODE = re.compile(r"^\s*(#{1,6}|[-*+]|\d+[.)])\s+\S")


def path():
    block = os.environ.get("REX_BLOCK", "")
    name = re.sub(r"[^A-Za-z0-9-]", "", re.sub(r"^block:", "", block)) or "default"
    return os.path.join(os.path.expanduser("~"), ".cache", "claude-mindmap", name + ".md")


def show(target):
    """Opens the page that draws the map kept at `target`; says so, or why not."""
    page = os.path.join(os.path.dirname(os.path.abspath(__file__)), "mindmap.html")
    url = "file://" + page + "?file=" + target[:-3] + ".js"
    if sys.platform != "darwin":
        return "Open " + url + " in a browser to see it."
    # `open` drops the query of a file URL, so it opens a page that goes on to
    # the URL instead.
    hop = target[:-3] + ".html"
    with open(hop, "w", encoding="utf-8") as f:
        f.write('<!DOCTYPE html><meta charset="utf-8"><title>Mind map</title>'
                "<script>location.replace(" + json.dumps(url) + ")</script>\n")
    if subprocess.run(["open", hop], check=False).returncode != 0:
        return "Could not open " + hop + "."
    return "Opened it in the browser."


def main():
    target = path()
    args = sys.argv[1:]
    if args == ["--path"]:
        print(target)
        return 0
    if args not in ([], ["--open"]):
        print(__doc__, file=sys.stderr)
        return 2
    is_first = not os.path.exists(target)

    outline = "" if sys.stdin.isatty() else sys.stdin.read()
    if args == ["--open"] and outline.strip() == "":
        if is_first:
            print("mindmap: this session has no map yet.", file=sys.stderr)
            return 1
        print(show(target))
        return 0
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

    said = f"Mind map updated: {nodes} nodes."
    if is_first or args == ["--open"]:
        said += " " + show(target)
    else:
        said += " The open page draws it by itself."
    print(said)
    return 0


if __name__ == "__main__":
    sys.exit(main())
