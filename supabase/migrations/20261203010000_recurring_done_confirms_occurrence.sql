-- E29: «تم» على ميعاد متكرر (من الشات أو من نسخة تطبيق قديمة) = تأكيد للمرة الحالية بس، والسلسلة مابتتقفلش.
--   * تريجر على الجدول نفسه، عشان يغطي الباب (appointment.updated) والكتابة المباشرة من النسخ القديمة.
--   * upcoming ⇒ done على متكرر: الحالة بتفضل upcoming، وصف في zad_appointment_confirmations؛ باقي الأعمدة بتتكتب عادي.
--   * اختيار المرة زي «تم» من الباب (20261203000000): آخر تذكير عدّى ميعاده من ١٢ ساعة بالكتير، وإلا starts_at.
--   * cancelled والمسح والمرة الواحدة (ومنها كرون المواعيد الفايتة) زي ما هم.

create or replace function public.zad_recurring_done_to_confirmation()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $fn$
declare
  v_occ timestamptz;
begin
  new.status := old.status;
  select max((r.facts ->> 'starts_at')::timestamptz) into v_occ from public.zad_voice_moments r
   where r.user_id = old.user_id and r.moment = 'appointment_soon' and r.facts ->> 'appointment_id' = old.id::text
     and (r.facts ->> 'starts_at')::timestamptz <= now()
     and (r.facts ->> 'starts_at')::timestamptz > now() - interval '12 hours';
  if v_occ is null then
    v_occ := old.starts_at;
    -- النسخة القديمة بتعيد الإرسال لما تقرا 'upcoming'، والكرون ممكن يكون نقل الصف: الإعادة ماتأكدش مرة لسه ماجتش.
    if v_occ > now() and exists (select 1 from public.zad_appointment_confirmations c
         where c.appointment_id = old.id and c.confirmed_at > now() - interval '1 hour') then
      return new;
    end if;
  end if;
  insert into public.zad_appointment_confirmations (appointment_id, occurrence_at, user_id)
  values (old.id, v_occ, old.user_id)
  on conflict (appointment_id, occurrence_at) do nothing;
  return new;
end
$fn$;
revoke all on function public.zad_recurring_done_to_confirmation() from public, anon, authenticated;

drop trigger if exists zad_appointments_recurring_done on public.zad_appointments;
create trigger zad_appointments_recurring_done
  before update of status on public.zad_appointments
  for each row
  when (old.status = 'upcoming' and new.status = 'done' and old.recurrence <> 'once' and new.recurrence <> 'once')
  execute function public.zad_recurring_done_to_confirmation();
