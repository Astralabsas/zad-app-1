-- 20261203110000: فرد العيلة بيتسمى باسم حسابه لما مايكتبش اسم، والصفوف القديمة العامة بتتصلح.
\set ON_ERROR_STOP on
do $$
declare
  v jsonb;
  v_code text;
begin
  -- القديم.
  assert (select alias from family_members where user_id = '00000000-0000-0000-0000-000000000001') = 'منى', 'placeholder backfilled';
  assert (select alias from family_members where user_id = '00000000-0000-0000-0000-000000000002') = 'بابا', 'typed alias kept';
  assert (select alias from family_members where user_id = '00000000-0000-0000-0000-000000000003') = 'فرد من العيلة', 'no name: unchanged';

  -- إنشاء من غير اسم.
  perform set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000000004"}', true);
  v := zad_create_family();
  v_code := v ->> 'invite_code';
  assert (select alias from family_members where id = (v ->> 'member_id')::uuid) = 'سلمى', 'creator takes account name';

  -- انضمام بمسافات بس.
  perform set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000000005"}', true);
  v := zad_join_family(v_code, '  ');
  assert (select alias from family_members where id = (v ->> 'member_id')::uuid) = 'كريم', 'joiner takes account name';

  -- حساب من غير اسم: الاسم العام زي الأول.
  perform set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000000006"}', true);
  v := zad_join_family(v_code);
  assert (select alias from family_members where id = (v ->> 'member_id')::uuid) = 'فرد من العيلة', 'no name: placeholder';
  delete from family_members where id = (v ->> 'member_id')::uuid;
  v := zad_join_family(v_code, 'جدو');
  assert (select alias from family_members where id = (v ->> 'member_id')::uuid) = 'جدو', 'typed alias wins';
end $$;
