import { atom, read, update } from 'claude-code'
import type { EngineInterface, Register } from 'claude-code'

import type { Meter, Plan, Row, Section } from '../types'

const PANE = 'zad-or-plan'
const TITLE = 'خطة زاد'
const REL = 'docs/agent/ZAD_REMAINING.md'
// The list lives on its own branch until it is merged: its worktree first, then git.
const ROOT = '/workspaces/zad-app-1'
const FILES = [`${ROOT}/.claude/worktrees/remaining/${REL}`, `${ROOT}/${REL}`]
const REFS = ['origin/docs/zad-remaining', 'origin/main']
const OPEN = ['🔧', '🟡', '⬜', '⛔']

const EMPTY: Plan = { now: '', latest: [], sections: [], read: false }
const plan = atom({ plugin: 'zad-or-plan', key: 'plan' } as const, EMPTY, { shape: 'plan-3' })
const meter = atom({ plugin: 'zad-or-plan', key: 'meter' } as const, { limits: [] } as Meter, {
  shape: 'meter-1',
})

const plain = (s: string) => s.replace(/\*\*/g, '').replace(/`/g, '').trim()

/** `## section` headings, `| status | id | item | note |` rows, the «دلوقتي» line, and the
 * bullets written under the dated «تحديث» headings (the last few are the newest). */
export function parsePlan(text: string): Plan {
  const sections: Section[] = []
  const latest: string[] = []
  let now = ''
  let isUpdate = false
  for (const line of text.split('\n')) {
    if (line.startsWith('**دلوقتي:**')) now = plain(line)
    else if (line.startsWith('## ')) {
      isUpdate = line.includes('تحديث')
      sections.push({ title: line.slice(3).trim(), rows: [] })
    } else if (line.startsWith('|')) {
      const [status = '', id = '', name = ''] = line.split('|').slice(1, -1).map(c => c.trim())
      if (status === '✅' || OPEN.includes(status)) {
        sections.at(-1)?.rows.push({ status, id, name: plain(name) })
      }
    } else if (isUpdate && line.startsWith('- ')) latest.push(plain(line.slice(2)))
  }
  return { now, latest: latest.slice(-4), sections: sections.filter(s => s.rows.length > 0), read: true }
}

const rowsOf = (p: Plan): Row[] => p.sections.flatMap(s => s.rows)
const count = (p: Plan, status: string) => rowsOf(p).filter(r => r.status === status).length
const summary = (p: Plan) => `زاد: باقي ${rowsOf(p).length - count(p, '✅')} من ${rowsOf(p).length}`

const bar = (pct: number, n = 16) => {
  const filled = Math.max(0, Math.min(n, Math.round((pct / 100) * n)))
  return '█'.repeat(filled) + '░'.repeat(n - filled)
}

async function load($: EngineInterface): Promise<string> {
  for (const file of FILES) {
    if (await $.fs.exists(file)) return $.fs.read(file)
  }
  for (const ref of REFS) {
    const out = await $.process.run(['git', 'show', `${ref}:${REL}`], { cwd: ROOT })
    if (out.exitCode === 0 && out.stdout) return out.stdout
  }
  throw new Error(`${REL} مش لاقيه`)
}

async function refresh($: EngineInterface): Promise<void> {
  try {
    const parsed = parsePlan(await load($))
    const before = await read($, plan)
    if (JSON.stringify(before) === JSON.stringify(parsed)) return
    await update($, plan, () => parsed)
    const m = await read($, meter)
    $.ui.status(`${summary(parsed)}${m.ctxPercent === undefined ? '' : ` · context ${Math.round(m.ctxPercent)}%`}`)
  } catch (err) {
    await update($, plan, p => ({ ...p, read: false, error: String(err).slice(0, 200) }))
    $.ui.status('خطة زاد: الملف مش لاقيه')
  }
}

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    await $.command.register({ name: 'zad-plan', description: 'خطة زاد: الباقي والكونتكست والكوتة' })
    await $.command.register({ name: 'zad-left', description: 'خطة زاد: الباقي والكونتكست والكوتة' })
    await refresh($)
    $.clock.every(5000, () => refresh($))
    void $.ui.open({ id: PANE, title: TITLE })
    return next(e)
  })

  for (const command of ['zad-plan', 'zad-left']) {
    on('command.run', { command }, async $ => {
      await refresh($)
      const placed = await $.ui.open({ id: PANE, title: TITLE })
      const p = await read($, plan)
      if (!p.read) return { text: p.error ?? 'الخطة مش لاقيها' }
      const left = rowsOf(p).filter(r => r.status !== '✅').map(r => `${r.status} ${r.id} ${r.name}`)
      const text = [summary(p), p.now, '', ...left].join('\n')
      return { text: placed.isPlaced ? summary(p) : text }
    })
  }

  on('session.measure', async ($, e, next) => {
    await update($, meter, () => ({
      ctxPercent: e.context.percent,
      ctxTokens: e.context.tokens,
      ctxWindow: e.context.window,
      limits: e.rateLimits.map(r => ({ kind: r.kind, percentUsed: r.percentUsed, resetsAt: r.resetsAt })),
    }))
    return next(e)
  })

  on('ui.render', { component: 'Pane', requestId: PANE }, async ($, e) => {
    const { Box, Text } = $.ui.resolve(e)
    const p = await read($, plan)
    const m = await read($, meter)
    const total = rowsOf(p).length
    const done = count(p, '✅')
    return (
      <Box flexDirection="column">
        <Text bold>Context</Text>
        <Text>
          {m.ctxPercent === undefined
            ? 'لسه مفيش قراءة'
            : `${bar(m.ctxPercent)} ${Math.round(m.ctxPercent)}%  ${m.ctxTokens ?? '?'} / ${m.ctxWindow ?? '?'}`}
        </Text>
        <Text bold>الكوتة</Text>
        {m.limits.length === 0 ? <Text dimColor>لسه مفيش قراءة</Text> : null}
        {m.limits.map(l => (
          <Text>
            {l.kind}: {bar(l.percentUsed)} {Math.round(l.percentUsed)}%
            {l.resetsAt ? `  ترجع ${l.resetsAt}` : ''}
          </Text>
        ))}
        <Text> </Text>
        {p.read ? (
          <Box flexDirection="column">
            <Text bold>
              باقي {total - done} من {total} · اتقفل {done}
            </Text>
            <Text>{bar(total ? (done / total) * 100 : 0)}</Text>
            <Text dimColor>
              🔧 شغال {count(p, '🔧')}  🟡 ناقص {count(p, '🟡')}  ⬜ مابدأش {count(p, '⬜')}  ⛔ مستنيك{' '}
              {count(p, '⛔')}
            </Text>
            {p.now ? <Text>{p.now}</Text> : null}
            {p.latest.length > 0 ? <Text bold>آخر تحديثات</Text> : null}
            {p.latest.map(line => (
              <Text dimColor>• {line.slice(0, 300)}</Text>
            ))}
            {p.sections.map(s => (
              <Box flexDirection="column" marginTop={1}>
                <Text bold>
                  {s.title} (باقي {s.rows.filter(r => r.status !== '✅').length})
                </Text>
                {s.rows
                  .filter(r => r.status !== '✅')
                  .map(r => (
                    <Text>
                      {r.status} {r.id} {r.name}
                    </Text>
                  ))}
              </Box>
            ))}
          </Box>
        ) : (
          <Text dimColor>{p.error ?? `مش لاقي ${REL}`}</Text>
        )}
      </Box>
    )
  })
}
