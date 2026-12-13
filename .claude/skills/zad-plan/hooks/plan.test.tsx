import { expect, test } from 'claude-code/testing'

const PLAN = `- ١٣/١٢ (المالك وافق على ترتيب ١.٧ ← ٢.٤ ← ٢.١): مفيش فلاج جديد.

## كمّل من هنا (آخر تسليم: ١٣/١٢/٢٠٢٦)

- **وقفنا:** مايجريشن ٢.٢ وقع على الإنتاج.

## ١. الثقة والأرقام صح

| حالة | رقم | إيه | القبول | الرجوع |
|---|---|---|---|---|
| ✅ | 1.7 | دقة العملة بالفلس (#1140) | ٣٥٠٫١٢٥ | revert |
| ⬜ | 1.16 | الصوت مايقعش | Gemini واقف | revert |
| ⏳ | 0.1 | جولة الزراير | | |
`

const PANE = {
  plugin: 'zad-plan',
  component: 'Pane',
  requestId: 'zad-plan',
  props: { title: 'x', isFocused: false, bodyColumns: 60, placement: 'dock', scroll: { offset: 0, bodyRows: 40 }, view: {} },
} as const

test('the pane shows the order, where we stopped, and what is left', async ($, on) => {
  on('command.register', () => ({ value: { command: 'zad-plan' } }))
  on('ui.open', () => ({ value: { isPlaced: true } }))
  on('ui.status', () => ({ value: undefined }))
  on('clock.every', () => ({ value: undefined }))
  on('fs.exists', () => ({ value: true }))
  on('fs.read', () => ({ value: PLAN }))
  on('process.run', () => ({ value: { exitCode: 1, stdout: '', stderr: '' } }))
  on('session.start', (_, e) => ({ cwd: e.cwd }))

  await $.session.start({ cwd: '/workspaces/zad-app-1', surface: 'vscode', isInteractive: true })
  const ui = await $.ui.mount({ ...PANE, surface: 'vscode' })
  expect(await ui.find({ type: 'Text', text: /اتقفل 1 من 3/ })).toBeTruthy()
  expect(await ui.find({ type: 'Text', text: /1\/3 ١. الثقة/ })).toBeTruthy()
  expect(await ui.find({ type: 'Text', text: /وافق على ترتيب/ })).toBeTruthy()
  expect(await ui.find({ type: 'Text', text: /مايجريشن ٢.٢/ })).toBeTruthy()
  expect(await ui.find({ type: 'Text', text: /الصوت مايقعش/ })).toBeTruthy()
  await ui.unmount()
})
