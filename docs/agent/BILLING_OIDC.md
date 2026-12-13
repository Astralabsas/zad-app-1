# تفعيل OIDC لإشعارات الفوترة (بند 1.12)

ده توثيق Pub/Sub push (توكن موقّع من جوجل)، مش GitHub Workload Identity. مفيش أي تغيير في GitHub workflows.
الكود جاهز والافتراضي `BILLING_AUTH_MODE=secret` (يعني مفيش حاجة اتغيّرت لحد ما تظبط السيكريتس).

1. في Google Cloud: اعمل Service Account جديد للـpush (أو استخدم واحد موجود). **ماتديلوش أي صلاحيات إضافية.**
2. في Pub/Sub افتح الـpush subscription بتاع RTDN، فعّل **Enable authentication**، اختار الـService Account ده، والـ**Audience** = رابط الدالة بالظبط: `https://<project>.supabase.co/functions/v1/zad-billing-webhook`.
3. في Supabase secrets ضيف: `BILLING_PUBSUB_AUDIENCE` (نفس الـaudience)، `BILLING_PUBSUB_SA_EMAIL` (إيميل الـService Account)، `BILLING_AUTH_MODE=both`.
4. ابعت Test notification من Play Console وشوف لوج الدالة: لازم يظهر `[RTDN] auth used: oidc` (لو ظهر `secret` يبقى الـOIDC مش شغال، راجع الـaudience والإيميل).
5. لما `oidc` يظهر ثابت، غيّر `BILLING_AUTH_MODE=oidc` وشيل `?secret=...` من الـpush endpoint. بعدها أي طلب بالسيكريت بيرجع 401.
6. الرجوع: `BILLING_AUTH_MODE=secret` ورجّع `?secret=` في الـendpoint لو اتشال.
