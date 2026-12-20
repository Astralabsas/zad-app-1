-- 8.3: «عيلتي تراعي وقت نومي»: موافقة صاحب الحساب إن زاد يراعي وقت نومه لما يرتب يوم العيلة. مقفولة افتراضياً.
--   settings.app_flag_set {setting: 'share_rest', on} ⇐ نفس باب مفاتيح التطبيق.
-- الجرعات مابتتشاركش خالص. الرجوع: revert للكود؛ العمود false يعني السلوك القديم.

alter table public.zad_users add column if not exists share_rest_times boolean not null default false;
comment on column public.zad_users.share_rest_times is
  '8.3: صاحب الحساب وافق إن وقت نومه يتراعى في ترتيب يوم عيلته. false = محدش في البيت بيعرفه.';

do $patch$
declare
  v_def text := pg_get_functiondef('public.zad_intent_settings(uuid, text, jsonb, timestamptz)'::regprocedure);
  v_new text;
begin
  if position('share_rest_times' in v_def) > 0 then return; end if;
  v_new := replace(v_def, 'v_flag not in (''pet_calls'', ''food_pattern'')', 'v_flag not in (''pet_calls'', ''food_pattern'', ''share_rest'')');
  v_new := replace(v_new, 'if v_flag = ''pet_calls'' then', 'if v_flag = ''share_rest'' then
      v_before := jsonb_build_object(''share_rest_times'', v_row.share_rest_times);
      update public.zad_users set share_rest_times = v_on where id = p_uid;
      v_payload := v_payload || jsonb_build_object(''row_id'', p_uid, ''before'', v_before,
        ''after'', jsonb_build_object(''share_rest_times'', v_on));
    elsif v_flag = ''pet_calls'' then');
  if position('''food_pattern'', ''share_rest'')' in v_new) = 0 or position('set share_rest_times = v_on' in v_new) = 0 then
    raise exception 'zad_intent_settings: anchor not found for share_rest';
  end if;
  execute v_new;
end;
$patch$;
