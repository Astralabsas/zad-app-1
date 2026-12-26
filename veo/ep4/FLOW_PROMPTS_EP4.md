# باقة برومبتات Google Flow (Veo) — الحلقة ٤: «أقساط أبو فهد»

كل الصور المولّدة بـ **Nano Banana** جاهزة في `veo/ep4/plates/` بمقاس **9:16** وبثبات كامل لملامح عائلة أبو فهد وهوية المسلسل (كحلي ليلي + ذهبي دافئ).

## خطوات التشغيل السريعة في Google Flow
1. افتح **Google Flow** واختر **Frames to Video (Image-to-Video)** بنسبة **9:16**.
2. ارفع الصورة المذكورة في عمود **Start Frame** من مجلد `veo/ep4/plates/`.
3. انسخ البرومبت الإنجليزي المخصص لها بالظبط (مضبوط عشان يحافظ على ثبات الوجه والإضاءة ومن غير أي نص مكتوب).
4. نزّل كل كليب MP4 وحطّه داخل **`veo/ep4/flow_clips/`** بنفس الاسم المطلوب في الجدول (مثلاً `e4_payday.mp4`).
5. بعد ما تحط الكليبات (حتى لو جزء منها بس)، قولّي أو شغّل:
   ```bash
   bash veo/ep4/project/tools/sync_veo_ep4.sh
   ```
   والسكربت هيركّب كليبات Google Flow تلقائياً مكان الصور الثابتة في المونتاج ويرندر النسخة النهائية `hekayat-bayt-04.mp4`!

---

## جدول اللقطات والبرومبتات (8 لقطات + 3 جاهزين مسبقاً)

> **ملاحظة:** لقطات `e3_next.mp4` (أول لقطة ربط بالظرفين الحمر) و`n_open.mp4` و`n_happy.mp4` (زادو متحرك) و`e3_family.mp4` (العيلة على الكنبة) **موجودين متحركين جاهزين** بالفعل في المشروع — فالمجهود في Google Flow متركّز بس على الـ 8 لقطات الجديدة بتاعة الحلقة ٤!

### 1. `e4_payday.mp4` — لحظة نزول الراتب في السيارة (الهوك)
- **Start Frame:** `veo/ep4/plates/e4_payday.jpg` (جاهزة ومولّدة بـ Nano Banana!)
- **المشهد:** `hook` (0:00 – 0:03)
- **Google Flow Prompt:**
```text
Subtle natural cinematic motion. The Saudi man in the white thobe and red-and-white shemagh sits in the parked SUV looking down at his smartphone; a gentle warm relieved smile widens across his face as he nods slightly and shifts his thumb on the phone. Soft golden Riyadh city bokeh lights shimmer subtly through the car window. Slow smooth push-in camera movement. Stable face and identity, warm amber dashboard glow against deep twilight navy, realistic 35mm documentary film look, no text, no distortion.
```

### 2. `e4_shock.mp4` — صدمة القسطين تحت اللمبة النحاسية (الهوك)
- **Start Frame:** `veo/ep4/plates/e4_shock.jpg` (جاهزة ومولّدة بـ Nano Banana — تكملة مباشرة لنهاية الحلقة ٣!)
- **المشهد:** `hook` (0:03 – 0:06.5)
- **Google Flow Prompt:**
```text
Dramatic subtle realistic acting. The Saudi man under the glowing brass pendant lamp freezes while staring at his smartphone; his eyes widen, eyebrows shoot up in stunned disbelief, he glances sharply down at the two red envelopes on the wooden table and then back at his phone with a slow breath of shock. Subtle cool blue flicker from the phone screen meets warm golden overhead lamp light. Very slow tight push-in camera. Stable face and identity, deep navy room, photorealistic documentary film, no text.
```

### 3. `e4_car_desk.mp4` — أبو فهد يراجع جدول الأقساط ومفتاح السيارة (التحقيق)
- **Start Frame:** `veo/ep4/project/public/ph/dad_calc.jpg` (أو ولّد النسخة الإضافية من `NANO_BANANA_EXTRA_PROMPTS.md`)
- **المشهد:** `who` (بداية التحقيق)
- **Google Flow Prompt:**
```text
Natural realistic human motion. The Saudi man sitting at the dark wooden table under the brass lamp slowly rubs his forehead, exhales softly, then lowers his hand to touch the car key fob and glance between the two red envelopes and the desk calendar. Faint dust motes drift slowly in the warm golden pool of lamp light. Very slow smooth dolly-in camera. Stable face and identity, moody deep navy shadows, photorealistic documentary cinema, no text.
```

### 4. `e4_mom_door.mp4` — أم فهد تذكّره بدفعة الإيجار (التحقيق)
- **Start Frame:** `veo/ep4/ref/e3_mom.jpg` (متوفر منها كليب `e3_mom.mp4` مدمج جاهز، أو حرّكها بجودة Veo)
- **المشهد:** `who` (مداخلة أم فهد)
- **Google Flow Prompt:**
```text
Natural calm human motion. The Saudi woman in the plum hijab and terracotta embroidered dress stands in the warm doorway, blinks gently, tilts her head slightly with a calm knowing expression, lifts the cream envelope slightly in one hand and makes a soft gentle reminding gesture with her other hand as she speaks calmly. Warm golden hallway light glows softly behind her. Nearly still camera with a gentle subtle push-in. Stable face and hijab, photorealistic documentary film, no text.
```

### 5. `e4_fahd_peek.mp4` — فهد يطل من الباب: رسوم الباص بعد يومين! (التحقيق)
- **Start Frame:** `veo/ep4/ref/e3_fahd.jpg` (متوفر منها كليب `e3_fahd.mp4` مدمج جاهز، أو حرّكها بجودة Veo)
- **المشهد:** `who` (مداخلة فهد الكوميدية)
- **Google Flow Prompt:**
```text
Playful candid child acting. The 10-year-old Saudi boy with curly black hair in a mustard-yellow hoodie peeks a little further around the wooden doorframe, raises the small folded paper slip with an apologetic cheeky grin, blinks and gives a tiny innocent shoulder shrug. Warm golden hallway backlight against deep navy room shadows. Nearly still camera with gentle slow push-in. Stable face and identity, natural realistic motion, photorealistic film still, no text.
```

### 6. `e4_gran_wisdom.mp4` — حكمة الجدة: «القسط ما فاجأك... إنت اللي نسيت موعده!»
- **Start Frame:** `veo/ep4/ref/e3_gran.jpg` (متوفر منها كليب `e3_gran.mp4` مدمج جاهز، أو حرّكها بجودة Veo)
- **المشهد:** `twist` (ذروة الحلقة)
- **Google Flow Prompt:**
```text
Warm expressive realistic acting. The 65-year-old Saudi grandmother with round glasses, white headscarf, and olive-green embroidered jalabiya sits beside her glowing brass lantern, smiles knowingly into the camera, blinks slowly, and gently taps her raised index finger once in wise emphasis while holding the tiny glass tea cup steady. Warm golden lantern light flickers softly on her embroidered robe. Very slow intimate push-in camera. Stable face and glasses, deep navy background, photorealistic documentary film, no text.
```

### 7. `e4_calm_home.mp4` — البيت الهادي والقهوة بعد ما أبو فهد رتّب مواعيده (الختام)
- **Start Frame:** `veo/ep4/project/public/ph/dad_happy2.jpg` أو `veo/ep4/ref/e3_family.jpg` (ومتوفر `e3_coffee.mp4` و`e3_family.mp4` جاهزين!)
- **المشهد:** `cta` (الحل والراحة)
- **Google Flow Prompt:**
```text
Warm peaceful evening atmosphere. The Saudi husband and wife sit relaxed on the sofa in their cozy navy-and-gold living room; Abu Fahd smiles with genuine relief as he glances gently at his wife and rests his phone down, while Um Fahd smiles warmly back. Faint delicate steam rises slowly from the two tiny coffee finjan cups beside the brass dallah on the wooden table. Gentle slow cinematic pull-back camera. Stable faces and wardrobe, golden warm lamp glow, photorealistic documentary cinema, no text.
```

### 8. `e4_next_ep5.mp4` — تشويقة الحلقة ٥: «السلفة المنسية» (مين عليه لمين؟)
- **Start Frame:** `veo/ep4/plates/e4_next_ep5.jpg` (جاهزة ومولّدة بـ Nano Banana!)
- **المشهد:** `outro` (تشويقة الحلقة الجاية)
- **Google Flow Prompt:**
```text
Subtle comic realism. In the warm dimly lit Saudi majlis, Abu Fahd scratches the side of his beard looking puzzled at the small folded note on the wooden table, then glances up awkwardly at his Saudi friend across from him; the friend raises his eyebrows, tilts his head and gestures slightly palm-up in polite confusion. Warm brass lantern light glows softly against deep navy walls. Slow subtle push-in camera. Stable faces and identities, photorealistic documentary film, no text.
```
