-- ٢٠٢٧: عيد الفطر ٩ مارس وعيد الأضحى ١٦ مايو في كل مكان (موافقة المالك ٢٠٢٦-١٢-٠٣). البذرة القديمة (20260722070000)
-- كانت ١٠ مارس و١٧ مايو، وoccasion.dart وseason.ts بيقولوا ٩ و١٦. التواريخ تقريبية وتتأكد برؤية الهلال الرسمية.
--
-- رمضان بينتهي ٨ مارس: لو فضل لـ٩ هيتداخل مع العيد وحملتين بنفس الأولوية تتنافسا على اليوم.
--
-- كل تحديث مشروط بالقيمة القديمة بالظبط، فأي تعديل يدوي مايتلمسش، والإعادة مابتعملش حاجة.

update public.seasonal_event_windows
   set end_date = '2027-03-08'
 where event_id = '00000000-0000-0000-0000-000000000001' and year = 2027
   and start_date::date = '2027-02-08' and end_date::date = '2027-03-09';

update public.seasonal_event_windows
   set start_date = '2027-03-09', end_date = '2027-03-11'
 where event_id = '00000000-0000-0000-0000-000000000002' and year = 2027
   and start_date::date = '2027-03-10' and end_date::date = '2027-03-12';

update public.seasonal_event_windows
   set start_date = '2027-05-16', end_date = '2027-05-19'
 where event_id = '00000000-0000-0000-0000-000000000003' and year = 2027
   and start_date::date = '2027-05-17' and end_date::date = '2027-05-20';
