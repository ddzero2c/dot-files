---
name: mindmap
description: Keep a mind map of the current conversation that the user views in the browser. Use when the user asks for a mind map or to update it ("更新心智圖", "mindmap"), and, once a map exists for this session, again whenever the shape of the conversation changes - a new topic, a decision, an open question settled or raised.
---

# Mind map of the conversation

The user sees the map drawn by markmap on a local page that redraws itself
whenever the outline changes. Your part is to write the outline.

## Write the map

Pass the whole outline, as Markdown, to the script beside this file:

```bash
python3 ~/.claude/skills/mindmap/write.py <<'OUTLINE'
# Root

## Branch
- item
  - detail
OUTLINE
```

It replaces the map of this session and prints the number of nodes. Send the
whole outline every time, not a change to it.

The first map of a session opens the page in the browser by itself. Later ones
do not, because the open page redraws itself and another tab would be in the
way. When the user asks to see the map again, having closed the page, run
`python3 ~/.claude/skills/mindmap/write.py --open < /dev/null`, or add `--open`
to an update. `--path` prints where the outline is kept.

## What makes a good map

- One `#` root, `##` for the main branches, nested `-` items below them.
- 4 to 7 main branches, 3 to 6 children under a branch, at most four levels
  and about forty nodes. Past that the map stops being scannable: merge or drop
  detail rather than add a level.
- A node is a noun phrase of one to three words (a few characters more in
  Chinese), never a sentence. When a term needs explaining, the term is the
  node and the explanation is its child.
- Keep sibling branches about equally deep: an uneven tree reads as unfinished.
- A map has no order. Keep sequences as a short list under one node.
- When updating, keep the branches and wording that still hold, so the map
  stays recognisable and what the user folded stays folded. Do not silently
  drop what is still true: if something no longer fits, park it under a branch
  for what was set aside.
- Write in the language the user writes in.

## When to update

Once a map exists for the session, update it when the conversation's shape
changes: a new topic, a decision, an open question settled or raised. At most
once per turn, never for small talk, and do not announce the update.
