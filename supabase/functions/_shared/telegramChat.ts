// البوت بيتكلم في الشات الخاص بس (قرار المالك): id الشات الخاص في تليجرام موجب، والجروب والسوبرجروب والقناة
// سالب. أي إرسال لعميل بيعدّي على الفحص ده. شات الأدمن (ZAD_ADMIN_CHAT_ID) ممكن يكون جروب ومابيعدّيش من هنا.
export function isPrivateChatId(chatId: unknown): boolean {
  return Number(chatId) > 0;
}
