# promo-shorts: سلسلة «بيت أبو الكراكيب»

فيديوهات 1080x1920 بسرعة 60fps بـRemotion. مستقل عن التطبيق.

```bash
cd promo-shorts
npm ci             # ملف الإنتاج واللقطات المطلوبة: PRODUCTION.md
npm run sfx        # لو public/sfx فاضي
npm run studio     # معاينة
npm run render:eg  # out/ep01-eg.mp4
npm run render:sa  # out/ep01-sa.mp4
```

- الكلام: `src/script.ts` (مصري `eg`، جداوي `sa`). الأرقام فيه للتوضيح.
- الأصوات: حط `public/voice/<eg|sa>/<اسم اللقطة>.mp3` وضيف الاسم في `src/voices.json`.
  أسماء اللقطات: hook huda tarek malak call zadoCalm scan breakdown left thread three cta.
- زادو منقول من `website/components/Zado.tsx`.
- رخصة Remotion: مجانية للأفراد والشركات لحد ٣ أشخاص، غير كده رخصة مدفوعة (remotion.dev/license).
