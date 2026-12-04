// إيميلات astralabs.supp@gmail.com المباشرة ⇒ تنبيه على شات الأدمن في تليجرام.
//
// التركيب (مرة واحدة، من حساب الدعم نفسه):
//  ١. script.google.com ← New project ← امسح اللي في Code.gs والصق الملف ده.
//  ٢. Project Settings ← Script properties، ضيف:
//       BOT_TOKEN      توكن بوت زاد (من BotFather)
//       ADMIN_CHAT_ID  نفس قيمة ZAD_ADMIN_CHAT_ID
//  ٣. من فوق اختار الدالة setup ودوس Run، ووافق على الأذونات.
//  ٤. للتجربة: ابعت إيميل للعنوان من حساب تاني، واستنى دقيقة.
//
// التوكن بيتحفظ في Script properties بس. ماتكتبوش في الكود، ومتشاركش المشروع ده مع حد.
// الرد على العميل من Gmail نفسه: الـReply على التنبيه في تليجرام مابيبعتش إيميل.

var TICKET_SUBJECT = '[زاد – دعم]'; // تذاكر التطبيق: بتوصل الأدمن من السيرفر، فبتتساب هنا
var BODY_LIMIT = 3000; // سقف رسالة تليجرام ٤٠٩٦

function setup() {
  var props = PropertiesService.getScriptProperties();
  if (!props.getProperty('BOT_TOKEN') || !props.getProperty('ADMIN_CHAT_ID')) {
    throw new Error('ضيف BOT_TOKEN و ADMIN_CHAT_ID في Script properties الأول');
  }
  // اللي وصل قبل التركيب مايتبعتش.
  if (!props.getProperty('LAST_MS')) props.setProperty('LAST_MS', String(Date.now()));
  ScriptApp.getProjectTriggers().forEach(function (t) {
    ScriptApp.deleteTrigger(t);
  });
  ScriptApp.newTrigger('forwardNewMail').timeBased().everyMinutes(1).create();
  send(props, 'تنبيهات إيميل الدعم اتشغّلت ✅');
}

function forwardNewMail() {
  var lock = LockService.getScriptLock();
  if (!lock.tryLock(0)) return;
  try {
    var props = PropertiesService.getScriptProperties();
    var last = Number(props.getProperty('LAST_MS') || Date.now());
    var me = Session.getEffectiveUser().getEmail().toLowerCase();
    var fresh = [];
    GmailApp.search('in:inbox newer_than:3d', 0, 50).forEach(function (thread) {
      thread.getMessages().forEach(function (m) {
        if (m.getDate().getTime() <= last) return;
        if (m.getFrom().toLowerCase().indexOf(me) !== -1) return;
        if (m.getSubject().indexOf(TICKET_SUBJECT) !== -1) return;
        fresh.push(m);
      });
    });
    fresh.sort(function (a, b) {
      return a.getDate() - b.getDate();
    });
    for (var i = 0; i < fresh.length && i < 20; i++) {
      var m = fresh[i];
      var body = m.getPlainBody().trim();
      if (body.length > BODY_LIMIT) body = body.slice(0, BODY_LIMIT) + '…';
      var text = '📧 إيميل دعم جديد\n' +
        'من: ' + m.getReplyTo() + '\n' +
        'الموضوع: ' + m.getSubject().slice(0, 200) + '\n\n' + body;
      // لو تليجرام رفض، نقف: المرة الجاية تعيد من نفس الإيميل.
      if (!send(props, text)) return;
      props.setProperty('LAST_MS', String(m.getDate().getTime()));
    }
  } finally {
    lock.releaseLock();
  }
}

function send(props, text) {
  var res = UrlFetchApp.fetch(
    'https://api.telegram.org/bot' + props.getProperty('BOT_TOKEN') + '/sendMessage',
    {
      method: 'post',
      contentType: 'application/json',
      payload: JSON.stringify({
        chat_id: props.getProperty('ADMIN_CHAT_ID'),
        text: text,
        disable_web_page_preview: true,
      }),
      muteHttpExceptions: true,
    },
  );
  if (res.getResponseCode() !== 200) {
    console.error('telegram ' + res.getResponseCode()); // من غير التوكن ولا النص
    return false;
  }
  return true;
}
