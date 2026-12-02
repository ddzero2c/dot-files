import { expect, test } from 'claude-code/testing'

const TOOL = 'mcp__mindmap__outline'
const OUTLINE = ['# Root', '## A', '- a1', '  - a1x', '- a2', '## B', '- b1'].join('\n')

test('the outline is written to the file of the Rex pane', async ($, on) => {
  const written: { path: string; text: string }[] = []
  on('env.get', (_, e) => ({
    value: e.name === 'HOME' ? '/home/me' : e.name === 'REX_BLOCK' ? 'block:01ab-cd' : undefined,
  }))
  on('fs.write', (_, e) => {
    written.push({ path: e.path, text: e.text })
    return { value: undefined }
  })

  const ran = await $.tool.call({ tool: TOOL, markdown: OUTLINE })

  expect(ran.result).toBe('Mind map updated: 7 nodes.')
  expect(written).toEqual([
    { path: '/home/me/.cache/claude-mindmap/01ab-cd.md', text: `${OUTLINE}\n` },
    { path: '/home/me/.cache/claude-mindmap/01ab-cd.js', text: `__mindmap(${JSON.stringify(OUTLINE)})\n` },
  ])
})

test('outside Rex the outline goes to one file', async ($, on) => {
  const paths: string[] = []
  on('env.get', (_, e) => ({ value: e.name === 'HOME' ? '/home/me' : undefined }))
  on('fs.write', (_, e) => {
    paths.push(e.path)
    return { value: undefined }
  })

  await $.tool.call({ tool: TOOL, markdown: OUTLINE })

  expect(paths).toEqual(['/home/me/.cache/claude-mindmap/default.md', '/home/me/.cache/claude-mindmap/default.js'])
})

test('an outline with nothing in it is refused and nothing is written', async ($, on) => {
  let writes = 0
  on('fs.write', () => {
    writes += 1
    return { value: undefined }
  })

  const ran = await $.tool.call({ tool: TOOL, markdown: 'just prose' })

  expect(ran.isError).toBe(true)
  expect(writes).toBe(0)
})
