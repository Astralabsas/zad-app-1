import { expect, test } from 'claude-code/testing'

import { ago, mergedLine, parsePlan, pullLine, runLine, shelfOf, stateKey } from './plan'

const PANE = {
  plugin: 'zad-plan',
  component: 'Pane',
  requestId: 'zad-plan',
  props: {
    title: 'خطة زاد',
    isFocused: false,
    bodyColumns: 40,
    placement: 'dock',
    scroll: { offset: 0, bodyRows: 20 },
    view: {},
  },
} as const

const FILE = `# خطة

## ١. السيرفر

| الحالة | الشغل | يتقفل لما |
|---|---|---|
| 🟢 | السيرفر رجع | الجوبات نجحت |
| ⬜ | يوم كامل سريع | من غير بطء |

## ٢. الدمج

| الحالة | الشغل | العميل هيلاقي إيه |
|---|---|---|
| 🟡 | الأيقونات (#7) | طقم واحد |
| 🟡 | العروض (#8) | كل يوم |
| ⬜ | المحاكي في السحابة | لفة كاملة |

## ٣. التجربة

| الحالة | الشغل | يتقفل لما |
|---|---|---|
| ⬜ | صورة فاتورة | تتحفظ |

## مستني منك

- موافقة على النشر

## قواعد

حاجة واحدة في مكان واحد
`

const MINUTE = 60_000
const NOW = 1_800_000_000_000

test('times read as a person says them', () => {
  expect(ago(NOW - 10_000, NOW)).toBe('دلوقتي')
  expect(ago(NOW - 12 * MINUTE, NOW)).toBe('من ١٢ دقيقة')
  expect(ago(NOW - 180 * MINUTE, NOW)).toBe('من ٣ ساعة')
})

test('a row says what GitHub says, without anyone writing it', () => {
  const check = (status: string, conclusion: string) => ({ __typename: 'CheckRun', status, conclusion })
  const preview = { __typename: 'StatusContext' }
  const open = (...statusCheckRollup: Parameters<typeof pullLine>[0]['statusCheckRollup']) =>
    pullLine({ number: 7, state: 'OPEN', statusCheckRollup })
  expect(open(check('COMPLETED', 'SUCCESS'), check('COMPLETED', 'SKIPPED'), preview)).toBe('الفحوص كلها عدّت، ومستني الدمج')
  expect(open(check('IN_PROGRESS', ''), check('COMPLETED', 'SUCCESS'))).toBe('الفحوص شغالة، باقي ١')
  expect(open(check('COMPLETED', 'FAILURE'), check('IN_PROGRESS', ''))).toBe('الفحوص: ١ وقع')
  expect(open(preview)).toBe('مستني الفحوص')
  expect(pullLine({ number: 7, state: 'MERGED', statusCheckRollup: [] })).toBe('اتدمج')
  const merged = (hoursAgo: number) => ({ mergedAt: new Date(NOW - hoursAgo * 60 * MINUTE).toISOString() })
  expect(mergedLine([merged(1), merged(23), merged(25)], NOW)).toBe('اتدمج في آخر ٢٤ ساعة: ٢')
  expect(mergedLine([merged(25)], NOW)).toBe('')
  const createdAt = new Date(NOW - 5 * MINUTE).toISOString()
  expect(runLine({ status: 'queued', conclusion: '', createdAt }, NOW)).toBe('شغال، بدأ من ٥ دقيقة')
  expect(runLine({ status: 'completed', conclusion: 'failure', createdAt }, NOW)).toMatch(/وقفت/)
  expect(stateKey('الأيقونات (#7)')).toBe('7')
  expect(stateKey('حاجة تانية')).toBe('')
})

test('the pane draws each step once, and a merge finishes its own row', async ($, on) => {
  on('command.register', () => ({ value: { command: 'zad-plan' } }))
  on('ui.open', () => ({ value: { isPlaced: true } }))
  on('session.start', (_, e) => ({ cwd: e.cwd }))
  on('clock.every', () => ({ deny: 'no timers in this test' }))
  on('clock.now', () => ({ value: NOW }))
  // Only what the pane reads of a helper.
  on('agent.list', () => ({
    value: [
      { description: 'مهام الليل على أجزاء', status: 'running' },
      { description: 'شغل خلص', status: 'completed' },
    ] as never,
  }))
  on('process.run', (_, e) => ({
    value: {
      exitCode: 0,
      stdout: e.argv.includes('pr')
        ? JSON.stringify([
          { number: 7, state: 'MERGED', mergedAt: new Date(NOW - 60 * MINUTE).toISOString(), statusCheckRollup: [] },
          { number: 8, state: 'OPEN', mergedAt: '', statusCheckRollup: [{ __typename: 'CheckRun', status: 'IN_PROGRESS', conclusion: '' }] },
        ])
        : e.argv.includes('run')
          ? JSON.stringify([{ status: 'in_progress', conclusion: '', createdAt: new Date(NOW - 5 * MINUTE).toISOString() }])
          // The plan comes from the branch that saved it last, not from a folder.
          : e.argv.includes('log')
            ? (e.argv.includes('--remotes') ? `abc123 ${NOW / 1000 - 9 * 60}\n` : '')
            : e.argv.includes('show')
              ? (e.argv.at(-1)?.startsWith('abc123:') ? FILE : '')
              : `${NOW / 1000 - 240}\n`,
      stderr: '',
      isStdoutTruncated: false,
      isStderrTruncated: false,
    },
  }))

  await $.session.start({ cwd: '/', surface: 'vscode', isInteractive: true })
  const ui = await $.ui.mount({ ...PANE, surface: 'vscode' })
  const says = (text: RegExp) => ui.find({ type: 'Text', text })
  expect(await says(/من ٤ دقيقة، والخطة اتكتبت من ٩ دقيقة/)).toBeTruthy()
  // GitHub answers after the pane is already on screen, and the merged row finishes by itself.
  for (let i = 0; i < 50 && !(await says(/🟢 الأيقونات/)); i++) await new Promise(done => setTimeout(done, 5))
  expect(await says(/🟢 الأيقونات/)).toBeTruthy()
  expect(await says(/^خلص 2 من 6$/)).toBeTruthy()
  expect(await says(/^1 من 3$/)).toBeTruthy()
  expect(await says(/🟡 العروض/)).toBeTruthy()
  expect(await says(/^الفحوص شغالة، باقي ١$/)).toBeTruthy()
  expect(await says(/شغال، بدأ من ٥ دقيقة/)).toBeTruthy()
  expect(await says(/اتدمج في آخر ٢٤ ساعة: ١/)).toBeTruthy()
  expect(await says(/مهام الليل على أجزاء/)).toBeTruthy()
  expect(await says(/شغل خلص/)).toBeFalsy()
  expect(await ui.find({ type: 'Markdown', text: /موافقة/ })).toBeTruthy()
  // Only the step being worked on is open: the others are a bar until pressed.
  expect(await says(/يوم كامل سريع/)).toBeFalsy()
  expect(await says(/صورة فاتورة/)).toBeFalsy()
  // The next row stays named on top whichever step is open.
  expect(await says(/^الجاي: العروض \(#8\)$/)).toBeTruthy()
  await ui.press({ key: 'open-٣. التجربة' })
  expect(await says(/صورة فاتورة/)).toBeTruthy()
  expect(await says(/^🟡 العروض/)).toBeFalsy()
  await ui.press({ key: 'open-قواعد' })
  expect((await ui.find({ key: 'open-قواعد' }))?.text).toBe('▾ قواعد')
  expect(await ui.find({ type: 'Markdown', text: /مكان واحد/ })).toBeTruthy()
  await ui.unmount()
})

const CYCLE = `# خطة

## ٠. اللي أي نشر واقف عليه

| الحالة | الشغل | يتقفل لما | الدليل |
|---|---|---|---|
| ⛔ | الفحوص بعد نقل المستودع | فحص يشتغل لوحده | CI |

## ١. خط الأساس

| الحالة | الشغل | يتقفل لما | الدليل |
|---|---|---|---|
| 🟡 | «آه» اتفاق (#9) | يتدمج | CI |
| ⬜ | امتحان المرونة | يتكتب وقع فين<br>خطوة خطوة | إنتاج |

## الفريق

| الحالة | مين | شغال على إيه |
|---|---|---|
| 🟡 | Sonnet | الخطوة ٢ |

## شغال على جنب

| الحالة | الشغل | يتقفل لما |
|---|---|---|
| 🟡 | صوت المنبّه | يرن على موبايل |

## اللي خلص

| الحالة | الشغل | اللي اتقاس |
|---|---|---|
| 🟢 | السيرفر رجع | الجوبات نجحت |
`

test('an old copy holding /zad-plan does not stop the pane: it opens under the second name', async ($, on) => {
  const asked: string[] = []
  on('command.register', (_, e) => {
    asked.push(e.name)
    return e.name === 'zad-plan' ? { deny: 'the plugin zad-or-plan registered it already' } : { value: { command: e.name } as never }
  })
  on('ui.open', () => ({ value: { isPlaced: true } }))
  on('session.start', (_, e) => ({ cwd: e.cwd }))
  on('clock.every', () => ({ deny: 'no timers in this test' }))
  on('clock.now', () => ({ value: NOW }))
  on('agent.list', () => ({ value: [] as never }))
  on('process.run', (_, e) => ({
    value: {
      exitCode: 0,
      stdout: e.argv.includes('log') ? `abc123 ${NOW / 1000 - 60}\n` : e.argv.includes('show') ? CYCLE : '[]',
      stderr: '',
      isStdoutTruncated: false,
      isStderrTruncated: false,
    },
  }))

  await $.session.start({ cwd: '/', surface: 'vscode', isInteractive: true })
  expect(asked).toEqual(['zad-plan', 'zad-plan-live'])
  const ui = await $.ui.mount({ ...PANE, surface: 'vscode' })
  expect(await ui.find({ type: 'Text', text: /^الجاي: «آه» اتفاق \(#9\)$/ })).toBeTruthy()
  await ui.unmount()
})

test('a row keeps its level of proof, and each part finds its shelf', () => {
  const { parts } = parsePlan(CYCLE)
  expect(parts.map(shelfOf)).toEqual(['step', 'step', 'team', 'side', 'done'])
  expect(parts[1]?.rows[1]).toEqual({ mark: '⬜', title: 'امتحان المرونة', doneWhen: 'يتكتب وقع فين\nخطوة خطوة', proof: 'إنتاج' })
  expect(parts[4]?.rows[0]?.proof).toBe('')
})

test('the pane says what waits outside, what is next, who works on what, and what is left and done', async ($, on) => {
  on('command.register', () => ({ value: { command: 'zad-plan' } }))
  on('ui.open', () => ({ value: { isPlaced: true } }))
  on('session.start', (_, e) => ({ cwd: e.cwd }))
  on('clock.every', () => ({ deny: 'no timers in this test' }))
  on('clock.now', () => ({ value: NOW }))
  on('agent.list', () => ({ value: [] as never }))
  on('process.run', (_, e) => ({
    value: {
      exitCode: 0,
      stdout: e.argv.includes('pr')
        ? JSON.stringify([{ number: 9, state: 'OPEN', mergedAt: '', statusCheckRollup: [] }])
        : e.argv.includes('run')
          ? '[]'
          : e.argv.includes('log')
            ? (e.argv.includes('--remotes') ? `abc123 ${NOW / 1000 - 60}\n` : '')
            : e.argv.includes('show')
              ? (e.argv.at(-1)?.startsWith('abc123:') ? CYCLE : '')
              : `${NOW / 1000 - 60}\n`,
      stderr: '',
      isStdoutTruncated: false,
      isStderrTruncated: false,
    },
  }))

  await $.session.start({ cwd: '/', surface: 'vscode', isInteractive: true })
  const ui = await $.ui.mount({ ...PANE, surface: 'vscode' })
  const says = (text: RegExp) => ui.find({ type: 'Text', text })
  expect(await says(/^واقف على حد بره الشغل: ١$/)).toBeTruthy()
  expect(await says(/^⛔ الفحوص بعد نقل المستودع$/)).toBeTruthy()
  // Only the numbered steps count toward the plan; the side work and the done part do not.
  expect(await says(/^خلص 0 من 3$/)).toBeTruthy()
  expect(await says(/^الجاي: «آه» اتفاق \(#9\)$/)).toBeTruthy()
  expect(await says(/^١\. خط الأساس · الدليل: CI/)).toBeTruthy()
  expect(await says(/^🟡 Sonnet: الخطوة ٢$/)).toBeTruthy()
  expect((await ui.find({ key: 'open-#فاضل' }))?.text).toBe('◂ فاضل ٣')
  expect((await ui.find({ key: 'open-#خلص' }))?.text).toBe('◂ خلص ١')
  expect((await ui.find({ key: 'open-شغال على جنب' }))?.text).toBe('◂ شغال على جنب: ١ فاضلين')
  expect(await says(/السيرفر رجع/)).toBeFalsy()
  await ui.press({ key: 'open-#خلص' })
  expect(await says(/^🟢 السيرفر رجع$/)).toBeTruthy()
  await ui.press({ key: 'open-#فاضل' })
  expect(await says(/^يتكتب وقع فين\nخطوة خطوة\nالدليل: إنتاج$/)).toBeTruthy()
  expect(await says(/السيرفر رجع/)).toBeFalsy()
  await ui.unmount()
})
