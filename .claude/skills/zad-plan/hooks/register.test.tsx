import { expect, test } from 'claude-code/testing'

import { ago, mergedLine, pullLine, runLine, stateKey } from './plan'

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

## بنعمل إيه دلوقتي

| الحالة | الشغل | العميل هيلاقي إيه |
|---|---|---|
| 🟡 | الأيقونات (#7) | طقم واحد |
| 🟡 | المحاكي في السحابة | لفة كاملة |

## وبعده على طول

القصة المركبة

## مستني منك

- موافقة على النشر

## المرحلة ١: الوصلات

| الحالة | الصف | يتقفل لما |
|---|---|---|
| ✅ | ١.١ الردود | الفحص الحي |
| 🟢 | ١.٣ الجرس | رسالة تجربة |
| 🟡 | ١.٢ التحليل | أول صبح |

## المرحلة ٢: الإثبات

| الحالة | الصف | يتقفل لما |
|---|---|---|
| ⬜ | ٢.١ الرئيسية | صور |

## قواعد

حاجة واحدة في مكان واحد
`

const STEPS = `## تليجرام
- [x] السبب
- [ ] الإرسال
- [ ] التعديل

## شغل خلص كله
- [x] خطوة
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
    pullLine({ number: 7, state: 'OPEN', mergedAt: null, statusCheckRollup })
  expect(open(check('COMPLETED', 'SUCCESS'), check('COMPLETED', 'SKIPPED'), preview)).toBe('الفحوص كلها عدّت، ومستني النشر')
  expect(open(check('IN_PROGRESS', ''), check('COMPLETED', 'SUCCESS'))).toBe('الفحوص شغالة، باقي ١')
  expect(open(check('COMPLETED', 'FAILURE'), check('IN_PROGRESS', ''))).toBe('الفحوص: ١ وقع')
  expect(open(preview)).toBe('مستني الفحوص')
  const merged = (hoursAgo: number) => ({
    number: 7, state: 'MERGED', mergedAt: new Date(NOW - hoursAgo * 60 * MINUTE).toISOString(), statusCheckRollup: [],
  })
  expect(pullLine(merged(1))).toBe('اتدمج')
  expect(mergedLine([merged(1), merged(23), merged(25), { ...merged(1), mergedAt: null }], NOW)).toBe('اتدمج في آخر ٢٤ ساعة: ٢')
  expect(mergedLine([merged(25)], NOW)).toBe('')
  const createdAt = new Date(NOW - 5 * MINUTE).toISOString()
  expect(runLine({ status: 'queued', conclusion: '', createdAt }, NOW)).toBe('شغال، بدأ من ٥ دقيقة')
  expect(runLine({ status: 'completed', conclusion: 'failure', createdAt }, NOW)).toMatch(/وقفت/)
  expect(stateKey('الأيقونات (#7)')).toBe('7')
  expect(stateKey('حاجة تانية')).toBe('')
})

test('the pane says what is done now, what is next, and what waits', async ($, on) => {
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
      stdout: e.argv[0] === 'cat'
        ? STEPS
        : e.argv.includes('pr')
        ? JSON.stringify([
          { number: 7, state: 'MERGED', mergedAt: new Date(NOW - 60 * MINUTE).toISOString(), statusCheckRollup: [] },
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
  expect(await ui.find({ type: 'Text', text: /الأيقونات/ })).toBeTruthy()
  expect(await ui.find({ type: 'Text', text: /طقم واحد/ })).toBeTruthy()
  expect(await ui.find({ type: 'Markdown', text: /المركبة/ })).toBeTruthy()
  expect(
    await ui.find({ type: 'Text', text: /من ٤ دقيقة، والخطة اتكتبت من ٩ دقيقة/ }),
  ).toBeTruthy()
  // GitHub answers after the pane is already on screen.
  const merged = () => ui.find({ type: 'Text', text: /^اتدمج$/ })
  for (let i = 0; i < 50 && !(await merged()); i++) await new Promise(done => setTimeout(done, 5))
  expect(await merged()).toBeTruthy()
  expect(await ui.find({ type: 'Text', text: /اتدمج في آخر ٢٤ ساعة: ١/ })).toBeTruthy()
  expect(await ui.find({ type: 'Text', text: /شغال، بدأ من ٥ دقيقة/ })).toBeTruthy()
  expect(await ui.find({ type: 'Markdown', text: /موافقة/ })).toBeTruthy()
  expect(await ui.find({ type: 'Text', text: /مهام الليل على أجزاء/ })).toBeTruthy()
  expect(await ui.find({ type: 'Text', text: /شغل خلص/ })).toBeFalsy()
  // A job shows its own bar and the step it is on, and leaves when every step is done.
  expect(await ui.find({ type: 'Text', text: /1 من 3/ })).toBeTruthy()
  expect(await ui.find({ type: 'Text', text: /دلوقتي: الإرسال/ })).toBeTruthy()
  expect(await ui.find({ type: 'Text', text: /شغل خلص كله/ })).toBeFalsy()
  // Today's work has its own bar: none of its two rows is finished.
  expect(await ui.find({ type: 'Text', text: /^0 من 2$/ })).toBeTruthy()
  // One bar for the whole plan, and it moves when a row is finished.
  expect(await ui.find({ type: 'Text', text: /خلص 2 من 4، وعند العملاء 1/ })).toBeTruthy()
  // Ready on a branch counts as finished work; what customers have is said apart.
  expect(
    await ui.find({ type: 'Text', text: /2 من 3، وعند العملاء 1/ }),
  ).toBeTruthy()
  // The phases are bars until one is pressed.
  expect(await ui.find({ type: 'Text', text: /٢\.١/ })).toBeFalsy()
  await ui.press({ key: 'open-المرحلة ٢: الإثبات' })
  expect(await ui.find({ type: 'Text', text: /٢\.١/ })).toBeTruthy()
  await ui.press({ key: 'open-قواعد' })
  expect(await ui.find({ type: 'Markdown', text: /مكان واحد/ })).toBeTruthy()
  await ui.unmount()
})
