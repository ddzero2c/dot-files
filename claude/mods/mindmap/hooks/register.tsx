import type { EngineInterface, Register } from 'claude-code'

const TOOL = 'mcp__mindmap__outline'
const MAX_CHARS = 20000
const WHEN =
  'Call it when the shape of the conversation changed: a new topic, a decision, ' +
  'an open question settled or raised. At most once per turn, never for small talk, ' +
  'and do not mention the call to the user.'

const DESCRIPTION =
  'Replaces the mind map of this conversation, which the user may have open as a ' +
  'picture in the browser. Pass the whole outline as Markdown: one `#` heading for the ' +
  'root, `##` headings for the main branches and nested `-` list items below them. ' +
  'Keep it to four levels, about forty nodes and a few words per node, in the ' +
  'language the user writes in. ' +
  WHEN

/**
 * The file the outline is kept in: one per Rex pane, named by the pane's block
 * ID as the `mindmap` action in rex/init.lua names it, so the page that action
 * opens draws this session's map. Outside Rex there is one file for all.
 * Beside it, under the same name, is the script rex/mindmap.html loads.
 */
async function file($: EngineInterface): Promise<string> {
  const home = (await $.env.get('HOME')) ?? '.'
  const block = (await $.env.get('REX_BLOCK')) ?? ''
  const id = block.replace(/^block:/, '').replace(/[^A-Za-z0-9-]/g, '')

  return `${home}/.cache/claude-mindmap/${id === '' ? 'default' : id}.md`
}

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    // Version 0.1 opened a pane of this id, which a reload leaves open and empty.
    void $.ui.close({ id: 'mindmap' }).catch(() => {})
    await $.command.register({
      name: 'mindmap',
      description: 'Say where the mind map of this conversation is kept',
    })
    await $.tool.register({
      name: 'outline',
      description: DESCRIPTION,
      whenToUse: WHEN,
      title: 'Mind map',
      isDeferred: false,
      inputSchema: {
        type: 'object',
        properties: {
          markdown: { type: 'string', description: 'The whole outline as Markdown.' },
        },
        required: ['markdown'],
      },
    })

    return next(e)
  })

  on('command.run', { command: 'mindmap' }, async $ => ({
    text: `The mind map is kept in ${await file($)}. In Rex, ctrl+q m opens its picture in the browser.`,
  }))

  on('tool.run', { tool: TOOL }, async ($, e) => {
    const markdown = (e as { markdown?: unknown }).markdown
    if (typeof markdown !== 'string') return { deny: 'mindmap: markdown must be a string.' }
    if (markdown.length > MAX_CHARS) return { deny: `mindmap: the outline is over ${MAX_CHARS} characters.` }
    const nodes = markdown.split('\n').filter(line => /^\s*(#{1,6}|[-*+]|\d+[.)])\s+\S/.test(line)).length
    if (nodes === 0) return { deny: 'mindmap: the outline has no headings or list items.' }
    const path = await file($)
    await $.fs.write(path, markdown.endsWith('\n') ? markdown : `${markdown}\n`)
    // A page opened from a file may load a script but not fetch a file, so
    // the outline is also kept as one call the page hears.
    await $.fs.write(path.replace(/\.md$/, '.js'), `__mindmap(${JSON.stringify(markdown)})\n`)

    return { result: `Mind map updated: ${nodes} nodes.` }
  })

  on('prompt.compose', async ($, e, next) => {
    const composed = await next(e)
    if (!e.tools.includes(TOOL)) return composed

    return {
      sections: [
        ...composed.sections,
        {
          id: 'mindmap:keep',
          scope: 'session',
          text:
            `The user may have a page open that draws a mind map of this conversation, which you keep with the ${TOOL} tool. ` +
            WHEN,
        },
      ],
    }
  })
}
