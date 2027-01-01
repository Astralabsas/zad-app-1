import { atom, read, update } from 'claude-code'
import type { EngineInterface, Register } from 'claude-code'

import type { Live, Plan, PlanPart, PlanRow, States } from '../types'
import { ago, DELIVERED, EMULATOR, MERGED, mergedLine, parsePlan, pullLine, runLine, shelfOf, stateKey } from './plan'
import type { Pull, Run } from './plan'

const PANE = 'zad-plan'
const TITLE = 'خطة زاد'
const PLAN = 'docs/agent/ZAD_ONE_PRODUCT_PLAN.md'
const HERE = '/workspaces/zad-app-1'
const REPO = 'Astralabsas/zad-app-1'
// Shown open under the steps; everything else waits for a press.
const TOLD = 'مستني منك'
const LINKS = [
  '[الجرد الشامل](https://claude.ai/artifact/XMU9YNn34KbqAMUSihgxUp)',
  '[صور الشكل الجديد](https://claude.ai/artifact/ABxpgvDMmZkW6ysMJahjeh)',
  '[خريطة الربط](https://claude.ai/artifact/CaTS58HrPCT6oAmPCbEYVJ)',
].join(' · ')
// The two lists under the steps. Keys no part of the plan is titled with.
const LEFT = '#فاضل'
const DONE = '#خلص'

const EMPTY: Plan = { parts: [], error: 'بقرا الخطة…' }
const plan = atom({ plugin: 'zad-plan', key: 'plan' } as const, EMPTY, {
  // plan-3: a row carries its level of proof.
  shape: 'plan-3',
})
const tab = atom({ plugin: 'zad-plan', key: 'tab' } as const, '', {
  shape: 'tab-3',
})
const QUIET: Live = { helpers: [], move: '', written: '' }
const live = atom({ plugin: 'zad-plan', key: 'live' } as const, QUIET, {
  shape: 'live-6',
})
const NONE: States = {}
const states = atom({ plugin: 'zad-plan', key: 'states' } as const, NONE, {
  shape: 'states-1',
})

/** Every working folder shares one repository, so git knows the newest work whichever folder holds it. */
async function git($: EngineInterface, ...args: string[]): Promise<string> {
  const { stdout } = await $.process.run(['git', '-C', HERE, ...args])

  return stdout.trim()
}

/** The plan as last saved on any branch, here or on the remote (a fresh codespace has only main). A fixed folder went stale when the work moved to another one. */
async function readPlan($: EngineInterface): Promise<{ plan: Plan; writtenAt: number }> {
  try {
    const saved = await git($, 'log', '--branches', '--remotes', '-1', '--format=%H %ct', '--', PLAN)
    const [commit = '', at = ''] = saved.split(' ')
    const text = await git($, 'show', `${commit}:${PLAN}`)
    if (text !== '') return { plan: parsePlan(text), writtenAt: Number(at) * 1000 }
  } catch {
    // The message below.
  }

  return { plan: { ...EMPTY, error: 'ملف الخطة مش موجود: ' + PLAN }, writtenAt: 0 }
}

/** The running helpers, the last saved work, and when the plan was last written. */
async function readLive($: EngineInterface, writtenAt: number): Promise<Live> {
  const now = await $.clock.now()
  const last = await git(
    $, 'for-each-ref', 'refs/heads', 'refs/remotes', '--sort=-committerdate', '--count=1', '--format=%(committerdate:unix)',
  ).catch(() => '')
  const agents = await $.agent.list().catch(() => [])

  return {
    helpers: agents.filter(agent => agent.status === 'running').map(agent => agent.description),
    move: Number(last) > 0 ? ago(Number(last) * 1000, now) : '',
    written: writtenAt > 0 ? ago(writtenAt, now) : '',
  }
}

/** What GitHub says of the pull requests and of the emulator; a failed read keeps the last answer. */
async function refreshStates($: EngineInterface): Promise<void> {
  const ask = async <T,>(what: string[], fields: string): Promise<T[]> => {
    const { stdout } = await $.process.run([
      'gh', ...what, '-R', REPO, '--json', fields,
    ])
    return JSON.parse(stdout) as T[]
  }
  try {
    const [pulls, runs, merged] = await Promise.all([
      ask<Pull>(['pr', 'list', '--state', 'all', '-L', '40'], 'number,state,statusCheckRollup'),
      ask<Run>(['run', 'list', '--workflow', 'emulator-visual-check.yml', '-L', '1'], 'status,conclusion,createdAt'),
      // Listed by the day they were opened, so an old one merged today needs the longer list.
      ask<{ mergedAt: string }>(['pr', 'list', '--state', 'merged', '-L', '100'], 'mergedAt'),
    ])
    const next: States = Object.fromEntries(
      pulls.map(pull => [String(pull.number), pullLine(pull)]),
    )
    const now = await $.clock.now()
    next[MERGED] = mergedLine(merged, now)
    if (runs[0]) next[EMULATOR] = runLine(runs[0], now)
    await update($, states, () => next)
  } catch {
    // Offline or out of quota: the last answer stays on screen.
  }
}

async function refresh($: EngineInterface): Promise<void> {
  const { plan: next, writtenAt } = await readPlan($)
  if (JSON.stringify(await read($, plan)) !== JSON.stringify(next)) {
    await update($, plan, () => next)
  }
  const moved = await readLive($, writtenAt)
  if (JSON.stringify(await read($, live)) !== JSON.stringify(moved)) {
    await update($, live, () => moved)
  }
}

// An old checkout's copy of this pane (zad-or-plan) may hold the first name: the pane opens anyway, under the second.
const COMMANDS = ['zad-plan', 'zad-plan-live']

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    for (const name of COMMANDS) {
      const taken = await $.command
        .register({ name, description: 'افتح لوحة خطة زاد جنب الشات' })
        .then(() => false, () => true)
      if (!taken) break
    }
    await refresh($)
    void refreshStates($)
    $.clock.every(15_000, () => void refresh($))
    $.clock.every(60_000, () => void refreshStates($))
    void $.ui.open({ id: PANE, title: TITLE })

    return next(e)
  })

  for (const command of COMMANDS) {
    on('command.run', { command }, async $ => {
      await Promise.all([refresh($), refreshStates($)])
      await $.ui.open({ id: PANE, title: TITLE })

      return { text: 'اللوحة اتفتحت.' }
    })
  }

  on('ui.render', { component: 'Pane', requestId: PANE }, async ($, e) => {
    const { Box, Text, Button, Markdown, Progress } = $.ui.resolve(e)
    const { parts, error } = await read($, plan)
    const { helpers, move, written } = await read($, live)
    const said = await read($, states)
    const stateOf = (row: PlanRow) => said[stateKey(row.title)] ?? ''
    // A row that names a pull request is finished by its merge, with nobody ticking it.
    const isReady = (row: PlanRow) =>
      row.mark === '✅' || row.mark === '🟢' || stateOf(row) === DELIVERED
    const markOf = (row: PlanRow) => (isReady(row) && row.mark !== '✅' ? '🟢' : row.mark)
    const ready = (rows: PlanRow[]) => rows.filter(isReady).length
    const shelf = (name: ReturnType<typeof shelfOf>) => parts.filter(part => shelfOf(part) === name)
    const steps = shelf('step')
    const team = shelf('team').flatMap(part => part.rows)
    const side = shelf('side')
    const rest = shelf('text').filter(part => part.title !== TOLD)
    const told = parts.find(part => part.title === TOLD)
    const rows = steps.flatMap(part => part.rows)
    // What is left, in the plan's own order; what is done, from the steps, the side work and the part kept for it.
    const left = steps.flatMap(part => part.rows.filter(row => !isReady(row)).map(row => ({ part, row })))
    const done = [...rows, ...side.flatMap(part => part.rows), ...shelf('done').flatMap(part => part.rows)].filter(isReady)
    const waiting = left.filter(({ row }) => row.mark === '⛔')
    // Next is the row being worked on, else the first one nobody outside is holding.
    const next = left.find(({ row }) => row.mark === '🟡') ?? left.find(({ row }) => row.mark !== '⛔')
    // The step being worked on is open until another part is pressed.
    const current = steps.find(part => part.rows.some(row => markOf(row) === '🟡'))
      ?? steps.find(part => ready(part.rows) < part.rows.length)
    const open = (await read($, tab)) || (current?.title ?? '-')
    const toggle = (title: string) => () =>
      update($, tab, () => (open === title ? '-' : title))
    const door = ({ title }: Pick<PlanPart, 'title'>, label = title) => (
      <Button
        key={'open-' + title}
        label={(open === title ? '▾ ' : '◂ ') + label}
        onPress={toggle(title)}
      />
    )
    const proofOf = (row: PlanRow) => (row.proof !== '' ? `الدليل: ${row.proof}` : '')
    const line = (row: PlanRow) => (
      <Box flexDirection="column">
        <Text bold={markOf(row) === '🟡'}>
          {markOf(row)} {row.title}
        </Text>
        {!isReady(row) && stateOf(row) !== '' && <Text>{stateOf(row)}</Text>}
        <Text dimColor>{[row.doneWhen, proofOf(row)].filter(Boolean).join('\n')}</Text>
      </Box>
    )
    const count = (n: number) => n.toLocaleString('ar-EG')

    return (
      <Box flexDirection="column" gap={1}>
        {error !== '' && <Text color="warning">{error}</Text>}
        {waiting.length > 0 && (
          <Box flexDirection="column">
            <Text bold color="warning">واقف على حد بره الشغل: {count(waiting.length)}</Text>
            {waiting.map(({ row }) => (
              <Text color="warning">⛔ {row.title}</Text>
            ))}
          </Box>
        )}
        {rows.length > 0 && (
          <Progress
            label="وصلنا لفين"
            value={ready(rows)}
            max={rows.length}
            valueText={`خلص ${ready(rows)} من ${rows.length}`}
          />
        )}
        {next && (
          <Box flexDirection="column">
            <Text bold>الجاي: {next.row.title}</Text>
            <Text dimColor>{[next.part.title, proofOf(next.row), stateOf(next.row)].filter(Boolean).join(' · ')}</Text>
          </Box>
        )}
        {said[MERGED] && <Text>{said[MERGED]}</Text>}
        {move !== '' && (
          <Text dimColor>
            آخر شغل اتحفظ {move}، والخطة اتكتبت {written}
          </Text>
        )}
        {team.length > 0 && (
          <Box flexDirection="column">
            <Text bold>الفريق</Text>
            {team.map(row => (
              <Text>{row.mark} {row.title}: {row.doneWhen}</Text>
            ))}
          </Box>
        )}
        {helpers.length > 0 && (
          <Box flexDirection="column">
            <Text bold>مساعدين شغالين دلوقتي: {helpers.length.toLocaleString('ar-EG')}</Text>
            {helpers.map(task => (
              <Text dimColor>• {task}</Text>
            ))}
          </Box>
        )}
        {rows.length > 0 && (
          <Box flexDirection="column">
            {door({ title: LEFT }, `فاضل ${count(left.length)}`)}
            {open === LEFT && left.map(({ row }) => line(row))}
            {door({ title: DONE }, `خلص ${count(done.length)}`)}
            {open === DONE && done.map(row => <Text>{markOf(row)} {row.title}</Text>)}
          </Box>
        )}
        {steps.map(part => (
          <Box flexDirection="column" gap={1}>
            {door(part)}
            <Progress
              label="خلص"
              value={ready(part.rows)}
              max={part.rows.length}
              valueText={`${ready(part.rows)} من ${part.rows.length}`}
            />
            {open === part.title && part.rows.map(line)}
          </Box>
        ))}
        {side.map(part => (
          <Box flexDirection="column">
            {door(part, `${part.title}: ${count(part.rows.length - ready(part.rows))} فاضلين`)}
            {open === part.title && part.rows.map(line)}
          </Box>
        ))}
        {told && (
          <Box flexDirection="column">
            <Text bold>{told.title}</Text>
            <Markdown text={told.body} />
          </Box>
        )}
        <Box flexDirection="column">{rest.map(part => door(part))}</Box>
        {rest
          .filter(part => part.title === open)
          .map(part => (
            <Markdown text={part.body} />
          ))}
        <Markdown text={LINKS} />
      </Box>
    )
  })
}
