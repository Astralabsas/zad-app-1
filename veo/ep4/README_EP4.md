# الحلقة ٤: «أقساط أبو فهد» — حكاية بيت (باقة الإنتاج الكاملة)

> **العنوان:** قسطين، في نفس اليوم... وراتب واحد!  
> **القسم المعروض من تطبيق زاد:** الالتزامات (`obligations_section.dart`) + المتاح والمحجوز (`budget_available_card.dart`).  
> **الهوية البصرية والصوتية:** مطابقة للحلقة الأولى تماماً لربط المتابعين — برواز الحلقة الأولى (`border.png`)، شريط لوجو `زاد` + `حكاية بيت` العلوي، الختم الزمردي/المنت مع الزخرفة الدوّارة (`Rosette`)، الشرائط الليمونية والسلوجن الثابت («زاد، تدبير ذكي لبيت هادئ» + «بيت واحد، على نفس الصفحة»)، ونفس موسيقى الحلقة الأولى (`m_case.wav` + `riser.wav` + `m_warm_l.wav` + البصمة الصوتية `logo.wav`).

## خريطة الملفات
- **السيناريو المقطّع:** `veo/ep4/ep4.json`
- **دليل الصوت والراوي:** `veo/ep4/VOICE_SCRIPT_EP4.md`
- **لقطات Nano Banana المولّدة:** `veo/ep4/plates/` (`e4_payday.jpg`, `e4_shock.jpg`, `e4_next_ep5.jpg`)
- **شاشات التطبيق الحقيقية (1080×2400):** `veo/ep4/app/` (`obl_list.png`, `obl_budget.png`)
- **برومبتات Google Flow (Veo):** `veo/ep4/FLOW_PROMPTS_EP4.md`
- **برومبتات Nano Banana الإضافية:** `veo/ep4/NANO_BANANA_EXTRA_PROMPTS.md`
- **مجلد كليبات Google Flow:** `veo/ep4/flow_clips/` (حط هنا ملفات `.mp4` من Flow)
- **مجلد الصوت البديل (Gemini/Groq/ElevenLabs):** `veo/ep4/voice/`
- **مشروع Remotion الكامل:** `veo/ep4/project/src/ep4/` (`kit4.jsx`, `film.jsx`, `index.jsx`)
- **الفيديو النهائي:** `veo/ep4/hekayat-bayt-04.mp4`

## الأوامر السريعة
1. **إضافة كليبات Google Flow (تلقائياً):**
   ضع أي كليب MP4 من Flow داخل `veo/ep4/flow_clips/` (مثل `e4_payday.mp4`, `e4_shock.mp4`, `e4_next_ep5.mp4`) ثم شغّل:
   ```bash
   bash veo/ep4/project/tools/sync_veo_ep4.sh
   ```
2. **استبدال صوت الراوي بصوت أعمق (Gemini/Groq/ElevenLabs):**
   ضع `hook.wav..outro.wav` (أو `.mp3`) داخل `veo/ep4/voice/` ثم شغّل:
   ```bash
   bash veo/ep4/project/tools/swap_voice_ep4.sh
   ```
3. **فحص 12 لقطة مفتاحية سريعة:**
   ```bash
   bash veo/ep4/project/tools/preview_stills_ep4.sh
   ```
4. **رندر الحلقة النهائية (1080×1920 @ 30fps):**
   ```bash
   bash veo/ep4/project/tools/render_ep4.sh
   ```
