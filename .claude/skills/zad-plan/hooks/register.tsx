import { atom, read, update } from 'claude-code'
import type { EngineInterface, Register } from 'claude-code'

import type { Meter, Plan, Row, Section } from '../types'

const PANE = 'zad-plan'
const TITLE = 'خطة حلم زاد'
const REL = 'docs/agent/ZAD_ECOSYSTEM_PLAN.md'
const ROOT = '/workspaces/zad-app-1'
// The plan is often ahead on a docs branch before it reaches main: read every copy, keep the newest.
const REFS = ['origin/wip/dream-v3-save', 'origin/main']
const OPEN = ['🔧', '🟡', '⬜', '⛔', '⏳']
const DONE = '✅'

const EMPTY: Plan = { source: '', handoff: '', order: '', resume: [], sections: [], read: false }
const plan = atom({ plugin: 'zad-plan', key: 'plan' } as const, EMPTY, { shape: 'plan-1' })
const meter = atom({ plugin: 'zad-plan', key: 'meter' } as const, { limits: [] } as Meter, {
  shape: 'meter-1',
})

const plain = (s: string) => s.replace(/\*\*/g, '').replace(/`/g, '').trim()

/** `## ` sections with `| status | id | item | acceptance | rollback |` rows, the bullets under
 * «كمّل من هنا», and the owner's approved order line. */
export function parsePlan(text: string, source = ''): Plan {
  const sections: Section[] = []
  const resume: string[] = []
  let handoff = ''
  let order = ''
  let inResume = false
  for (const line of text.split('\n')) {
    if (line.startsWith('## ')) {
      const title = line.slice(3).trim()
      inResume = title.startsWith('كمّل من هنا')
      if (inResume) handoff = title
      sections.push({ title, rows: [] })
    } else if (line.startsWith('|')) {
      const [status = '', id = '', name = ''] = line.split('|').slice(1, -1).map(c => c.trim())
      if (status === DONE || OPEN.includes(status)) {
        sections.at(-1)?.rows.push({ status, id, name: plain(name) })
      }
    } else if (line.startsWith('- ')) {
      if (!order && line.includes('وافق على ترتيب')) order = plain(line.slice(2))
      if (inResume) resume.push(plain(line.slice(2)))
    }
  }
  return { source, handoff, order, resume, sections: sections.filter(s => s.rows.length > 0), read: true }
}

const rowsOf = (p: Plan): Row[] => p.sections.flatMap(s => s.rows)
const count = (p: Plan, status: string) => rowsOf(p).filter(r => r.status === status).length
const summary = (p: Plan) => `الحلم: باقي ${rowsOf(p).length - count(p, DONE)} من ${rowsOf(p).length}`

const pad = (s: string) => s.padEnd(8)

const bar = (pct: number, n = 16) => {
  const filled = Math.max(0, Math.min(n, Math.round((pct / 100) * n)))
  return '█'.repeat(filled) + '░'.repeat(n - filled)
}

/** Every copy of the plan, parsed; the one with the most closed rows is the newest. */
async function load($: EngineInterface): Promise<Plan> {
  const copies: Plan[] = []
  const local = `${ROOT}/${REL}`
  if (await $.fs.exists(local)) copies.push(parsePlan(await $.fs.read(local), 'الملف المحلي'))
  for (const ref of REFS) {
    const out = await $.process.run(['git', 'show', `${ref}:${REL}`], { cwd: ROOT })
    if (out.exitCode === 0 && out.stdout) copies.push(parsePlan(out.stdout, ref))
  }
  if (copies.length === 0) throw new Error(`${REL} مش لاقيه`)
  return copies.reduce((best, p) => (count(p, DONE) > count(best, DONE) ? p : best))
}

async function refresh($: EngineInterface): Promise<void> {
  try {
    const parsed = await load($)
    const before = await read($, plan)
    if (JSON.stringify(before) === JSON.stringify(parsed)) return
    await update($, plan, () => parsed)
    $.ui.status(summary(parsed))
  } catch (err) {
    await update($, plan, p => ({ ...p, read: false, error: String(err).slice(0, 200) }))
    $.ui.status('خطة الحلم: الملف مش لاقيه')
  }
}

const fetch = ($: EngineInterface) =>
  $.process.run(['git', 'fetch', '-q', 'origin'], { cwd: ROOT }).then(() => refresh($))

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    await $.command.register({ name: 'zad-plan', description: 'خطة حلم زاد: وقفنا فين والباقي' })
    await refresh($)
    $.clock.every(30_000, () => refresh($))
    $.clock.every(300_000, () => fetch($))
    void $.ui.open({ id: PANE, title: TITLE })
    return next(e)
  })

  on('command.run', { command: 'zad-plan' }, async $ => {
    await fetch($)
    const placed = await $.ui.open({ id: PANE, title: TITLE })
    const p = await read($, plan)
    if (!p.read) return { text: p.error ?? 'الخطة مش لاقيها' }
    const left = rowsOf(p).filter(r => r.status !== DONE).map(r => `${r.status} ${r.id} ${r.name}`)
    const text = [summary(p), p.order, '', ...p.resume, '', ...left].join('\n')
    return { text: placed.isPlaced ? summary(p) : text }
  })

  on('session.measure', async ($, e, next) => {
    await update($, meter, () => ({
      ctxPercent: e.context.percent,
      limits: e.rateLimits.map(r => ({ kind: r.kind, percentUsed: r.percentUsed, resetsAt: r.resetsAt })),
    }))
    return next(e)
  })

  on('ui.render', { component: 'Pane', requestId: PANE }, async ($, e) => {
    const { Box, Text } = $.ui.resolve(e)
    const p = await read($, plan)
    const m = await read($, meter)
    if (!p.read) return <Text dimColor>{p.error ?? `مش لاقي ${REL}`}</Text>
    const total = rowsOf(p).length
    const done = count(p, DONE)
    return (
      <Box flexDirection="column">
        <Text bold>الكونتكست والكوتة</Text>
        {m.ctxPercent === undefined ? (
          <Text dimColor>لسه مفيش قراءة</Text>
        ) : (
          <Text>
            {pad('context')} {bar(m.ctxPercent)} {Math.round(m.ctxPercent)}%
          </Text>
        )}
        {m.limits.map(l => (
          <Text>
            {pad(l.kind)} {bar(l.percentUsed)} {Math.round(l.percentUsed)}%{l.resetsAt ? `  ترجع ${l.resetsAt}` : ''}
          </Text>
        ))}
        <Box flexDirection="column" marginTop={1}>
          <Text bold>
            الخطة كلها: اتقفل {done} من {total}
          </Text>
          <Text>
            {bar(total ? (done / total) * 100 : 0)} {total ? Math.round((done / total) * 100) : 0}%
          </Text>
          <Text dimColor>
            ⏳ مستنيك {count(p, '⏳')}  🟡 ناقص {count(p, '🟡')}  ⬜ مابدأش {count(p, '⬜')} · من {p.source}
          </Text>
        </Box>
        <Box flexDirection="column" marginTop={1}>
          <Text bold>المراحل</Text>
          {p.sections.map(s => {
            const d = s.rows.filter(r => r.status === DONE).length
            return (
              <Text>
                {bar((d / s.rows.length) * 100, 10)} {d}/{s.rows.length} {s.title.slice(0, 40)}
              </Text>
            )
          })}
        </Box>
        {p.order ? (
          <Box flexDirection="column" marginTop={1}>
            <Text bold>الترتيب</Text>
            <Text>{p.order.slice(0, 400)}</Text>
          </Box>
        ) : null}
        <Box flexDirection="column" marginTop={1}>
          <Text bold>{p.handoff || 'كمّل من هنا'}</Text>
          {p.resume.map(line => (
            <Text dimColor>• {line.slice(0, 400)}</Text>
          ))}
        </Box>
        {p.sections.map(s => {
          const left = s.rows.filter(r => r.status !== DONE)
          return left.length === 0 ? null : (
            <Box flexDirection="column" marginTop={1}>
              <Text bold>
                {s.title} (باقي {left.length})
              </Text>
              {left.map(r => (
                <Text>
                  {r.status} {r.id} {r.name.slice(0, 120)}
                </Text>
              ))}
            </Box>
          )
        })}
      </Box>
    )
  })
}
