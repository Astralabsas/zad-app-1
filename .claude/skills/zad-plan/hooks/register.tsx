import { atom, read, update } from 'claude-code'
import type { EngineInterface, Register } from 'claude-code'

import type { Live, Plan, PlanRow, States } from '../types'
import { ago, EMULATOR, MERGED, mergedLine, parseJobs, parsePlan, pullLine, runLine, stateKey } from './plan'
import type { Pull, Run } from './plan'

const PANE = 'zad-plan'
const TITLE = 'خطة زاد'
const PLAN = 'docs/agent/ZAD_ONE_PRODUCT_PLAN.md'
// Ticked during the work itself: a step should not need a commit to show.
const STEPS = '/home/codespace/zad-reports/NOW.md'
const HERE = '/workspaces/zad-app-1'
const REPO = 'Astralabsas/zad-app-1'
const NOW = 'بنعمل إيه دلوقتي'
// Shown open under it, in this order; the rest waits for a press.
const TOLD = ['وبعده على طول', 'زاد بقى نظام واحد؟', 'مستني منك']
const MERGE = 'خطة الدمج النهائية'
const LINKS = [
  '[صور الشكل الجديد](https://claude.ai/artifact/ABxpgvDMmZkW6ysMJahjeh)',
  '[خريطة الربط](https://claude.ai/artifact/CaTS58HrPCT6oAmPCbEYVJ)',
].join(' · ')

const EMPTY: Plan = { parts: [], error: 'بقرا الخطة…' }
const plan = atom({ plugin: 'zad-plan', key: 'plan' } as const, EMPTY, {
  shape: 'plan-2',
})
const tab = atom({ plugin: 'zad-plan', key: 'tab' } as const, '', {
  shape: 'tab-2',
})
const QUIET: Live = { helpers: [], jobs: [], move: '', written: '' }
const live = atom({ plugin: 'zad-plan', key: 'live' } as const, QUIET, {
  shape: 'live-5',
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
  const steps = await $.process.run(['cat', STEPS]).then(ran => ran.stdout, () => '')
  const agents = await $.agent.list().catch(() => [])

  return {
    helpers: agents.filter(agent => agent.status === 'running').map(agent => agent.description),
    jobs: parseJobs(steps),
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

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    await $.command.register({
      name: 'zad-plan',
      description: 'افتح لوحة خطة زاد جنب الشات',
    })
    await refresh($)
    void refreshStates($)
    $.clock.every(15_000, () => void refresh($))
    $.clock.every(60_000, () => void refreshStates($))
    void $.ui.open({ id: PANE, title: TITLE })

    return next(e)
  })

  on('command.run', { command: 'zad-plan' }, async $ => {
    await Promise.all([refresh($), refreshStates($)])
    await $.ui.open({ id: PANE, title: TITLE })

    return { text: 'اللوحة اتفتحت.' }
  })

  on('ui.render', { component: 'Pane', requestId: PANE }, async ($, e) => {
    const { Box, Text, Button, Markdown, Progress } = $.ui.resolve(e)
    const { parts, error } = await read($, plan)
    const { helpers, jobs, move, written } = await read($, live)
    const said = await read($, states)
    const stateOf = (row: PlanRow) => said[stateKey(row.title)] ?? ''
    const isDone = (row: PlanRow) => row.mark === '✅'
    const isReady = (row: PlanRow) => isDone(row) || row.mark === '🟢'
    // What is being done comes first; what customers already have comes last.
    const order = ['🟡', '⛔', '🟢', '⬜', '✅']
    const working = [...(parts.find(part => part.title === NOW)?.rows ?? [])]
      .sort((a, b) => order.indexOf(a.mark) - order.indexOf(b.mark))
    // Several rows can wait on one pull request: its state is said once, on the first of them.
    const news = (row: PlanRow) =>
      working.find(other => stateKey(other.title) === stateKey(row.title)) === row ? stateOf(row) : ''
    const told = parts
      .filter(part => TOLD.includes(part.title))
      .sort((a, b) => TOLD.indexOf(a.title) - TOLD.indexOf(b.title))
    const phases = parts.filter(part => part.title !== NOW && part.rows.length > 0)
    const rest = parts.filter(
      part => part.rows.length === 0 && !told.includes(part),
    )
    // The merge plan is open until another part is pressed.
    const open = (await read($, tab)) || MERGE
    const toggle = (title: string) => () =>
      update($, tab, () => (open === title ? '-' : title))
    const steps = phases.flatMap(part => part.rows)
    const label = (title: string) => (open === title ? '▾ ' : '◂ ') + title

    return (
      <Box flexDirection="column" gap={1}>
        {error !== '' && <Text color="warning">{error}</Text>}
        {steps.length > 0 && (
          <Progress
            label="وصلنا لفين"
            value={steps.filter(isReady).length}
            max={steps.length}
            valueText={`خلص ${steps.filter(isReady).length} من ${steps.length}، وعند العملاء ${steps.filter(isDone).length}`}
          />
        )}
        {said[MERGED] && <Text>{said[MERGED]}</Text>}
        {jobs.map(job => (
          <Box flexDirection="column">
            <Text bold>{job.title}</Text>
            <Progress
              label="خطوات"
              value={job.done}
              max={job.total}
              valueText={`${job.done} من ${job.total}`}
            />
            <Text dimColor>دلوقتي: {job.next}</Text>
          </Box>
        ))}
        {helpers.length > 0 && (
          <Box flexDirection="column">
            <Text bold>مساعدين شغالين دلوقتي: {helpers.length.toLocaleString('ar-EG')}</Text>
            {helpers.map(task => (
              <Text dimColor>• {task}</Text>
            ))}
          </Box>
        )}
        {working.length > 0 && (
          <Box flexDirection="column" gap={1}>
            <Text bold>{NOW}</Text>
            <Progress
              label="خلص"
              value={working.filter(isReady).length}
              max={working.length}
              valueText={`${working.filter(isReady).length} من ${working.length}`}
            />
            {working.map(row => (
              <Box flexDirection="column">
                <Text>
                  {row.mark} {row.title}
                </Text>
                {news(row) !== '' && <Text bold>{news(row)}</Text>}
                <Text dimColor>{row.doneWhen}</Text>
              </Box>
            ))}
            {move !== '' && (
              <Text dimColor>
                آخر شغل اتحفظ {move}، والخطة اتكتبت {written}
              </Text>
            )}
          </Box>
        )}
        {told.map(part => (
          <Box flexDirection="column">
            <Text bold>{part.title}</Text>
            <Markdown text={part.body} />
          </Box>
        ))}
        {phases.length > 0 && <Text bold>الخطة كلها</Text>}
        {phases.map(part => (
          <Box flexDirection="column" gap={1}>
            <Button
              key={'open-' + part.title}
              label={label(part.title)}
              onPress={toggle(part.title)}
            />
            <Progress
              label="خلص"
              value={part.rows.filter(isReady).length}
              max={part.rows.length}
              valueText={`${part.rows.filter(isReady).length} من ${part.rows.length}، وعند العملاء ${part.rows.filter(isDone).length}`}
            />
            {open === part.title &&
              part.rows.map(row => (
                <Box flexDirection="column">
                  <Text bold={row.mark === '🟡'}>
                    {row.mark} {row.title}
                  </Text>
                  <Text dimColor>يتقفل لما: {row.doneWhen}</Text>
                </Box>
              ))}
          </Box>
        ))}
        <Box flexDirection="column">
          {rest.map(part => (
            <Button
              key={'open-' + part.title}
              label={label(part.title)}
              onPress={toggle(part.title)}
            />
          ))}
        </Box>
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
