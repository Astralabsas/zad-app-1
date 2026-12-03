import { expect, test } from 'claude-code/testing'

const PLAN = `**دلوقتي:** تقفيل الواجهة.

## الواجهة

| الحالة | رقم | البند | ملاحظة |
|---|---|---|---|
| ✅ | 26 | إعلان المكافأة | |
| 🟡 | 12 | أفاتارات العيلة | |

## تحديث ٢٠٢٦-١٢-٠٣

- اتدمج #952.
`

const PANE = {
  plugin: 'zad-or-plan',
  component: 'Pane',
  requestId: 'zad-or-plan',
  props: { title: 'x', isFocused: false, bodyColumns: 60, placement: 'dock', scroll: { offset: 0, bodyRows: 40 }, view: {} },
} as const

test('the pane shows what is left, the newest update, context and quota', async ($, on) => {
  on('command.register', () => ({ value: { command: 'zad-plan' } }))
  on('ui.open', () => ({ value: { isPlaced: true } }))
  on('ui.status', () => ({ value: undefined }))
  on('clock.every', () => ({ value: undefined }))
  on('fs.exists', () => ({ value: true }))
  on('fs.read', () => ({ value: PLAN }))
  on('session.start', (_, e) => ({ cwd: e.cwd }))

  await $.session.start({ cwd: '/workspaces/zad-app-1', surface: 'vscode', isInteractive: true })
  const ui = await $.ui.mount({ ...PANE, surface: 'vscode' })
  expect((await ui.find({ type: 'Text', text: /باقي 1 من 2/ }))).toBeTruthy()
  expect((await ui.find({ type: 'Text', text: /أفاتارات العيلة/ }))).toBeTruthy()
  expect((await ui.find({ type: 'Text', text: /#952/ }))).toBeTruthy()
  expect((await ui.find({ type: 'Text', text: /الكوتة/ }))).toBeTruthy()
  await ui.unmount()
})
