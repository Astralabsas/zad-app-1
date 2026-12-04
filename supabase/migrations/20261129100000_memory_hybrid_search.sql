-- P3.2 (docs/agent/ZAD_FAMILY_PLAN.md): hybrid memory search = Arabic-normalised text leg + cosine leg,
-- fused with Reciprocal Rank Fusion (k = 60). مش موصّل بـzad-brain لسه — دالة جاهزة بس.
--
--   1. zad_arabic_norm(text): نفس قواعد itemKey في zad-brain/shared.ts (تشكيل/تطويل، أ إ آ ⇒ ا، ى ⇒ ي، ة ⇒ ه،
--      lowercase) + الأرقام الهندية والفارسية ⇒ 0-9 (زي normalizeForMatch). من غير stemmer.
--   2. zad_memory_hybrid_search(): كل رجل أعلى 50، score = sum(1 / (60 + rank)). رجل الـvector زي
--      zad_memory_semantic_search بالظبط (superseded_by / valid_until / embedding not null)؛ رجل النص: كلمات
--      الاستعلام المنظَّفة (طول ≥ ٢، من غير تكرار) ضد الملاحظة المنظَّفة، الترتيب بعدد الكلمات المطابقة ثم
--      word_similarity. الملاحظة المتوقفة (paused_until في المستقبل) بتتستبعد من الاتنين. p_member: null = كل
--      البيت، وإلا ملاحظات الفرد + اللي مش مربوطة بفرد. service_role بس.
--      p_query_embedding null ⇒ رجل النص بس. الاستعلام فاضي ومفيش embedding ⇒ صفر صفوف.

create extension if not exists pg_trgm;

create or replace function public.zad_arabic_norm(p_text text)
returns text
language sql
immutable
parallel safe
set search_path = pg_catalog, pg_temp
as $function$
  select btrim(regexp_replace(
    translate(
      lower(regexp_replace(coalesce(p_text, ''), E'[\u064B-\u0652\u0640]', '', 'g')),
      'أإآٱىة٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹',
      'ااااي' || 'ه' || '01234567890123456789'
    ),
    '\s+', ' ', 'g'));
$function$;

create or replace function public.zad_memory_hybrid_search(
  p_user uuid,
  p_query_text text,
  p_query_embedding extensions.vector(768) default null,
  p_limit integer default 12,
  p_member uuid default null
)
returns table (
  id uuid, note text, scope text, confidence real, evidence_count integer,
  score real, vec_rank integer, txt_rank integer
)
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $function$
  with q as (
    select public.zad_arabic_norm(p_query_text) as norm
  ),
  tokens as (
    select distinct t as tok
      from q,
           regexp_split_to_table(
             regexp_replace(q.norm, E'[\\s.,;:!?()\\[\\]{}"''«»،؛؟/\\\\|+*=<>_-]+', ' ', 'g'), ' '
           ) as t
     where char_length(t) >= 2
  ),
  live as (
    select m.id, m.note, m.scope, m.confidence, m.evidence_count, m.embedding,
           public.zad_arabic_norm(m.note) as nnote
      from public.zad_memory m
     where m.user_id = p_user
       and m.superseded_by is null
       and (m.valid_until is null or m.valid_until > now())
       and (m.paused_until is null or m.paused_until <= now())
       and (p_member is null or m.member_id is null or m.member_id = p_member)
  ),
  vec as (
    select l.id,
           (row_number() over (order by l.embedding <=> p_query_embedding, l.id))::int as r
      from live l
     where p_query_embedding is not null and l.embedding is not null
     order by l.embedding <=> p_query_embedding, l.id
     limit 50
  ),
  txt as (
    select s.id,
           (row_number() over (order by s.hits desc, s.sim desc, s.id))::int as r
      from (
        select l.id,
               (select count(*) from tokens k where position(k.tok in l.nnote) > 0) as hits,
               word_similarity((select norm from q), l.nnote) as sim
          from live l
      ) s
     where s.hits > 0
     order by s.hits desc, s.sim desc, s.id
     limit 50
  ),
  fused as (
    select coalesce(v.id, t.id) as id, v.r as vr, t.r as tr,
           coalesce(1.0 / (60 + v.r), 0) + coalesce(1.0 / (60 + t.r), 0) as sc
      from vec v
      full join txt t on t.id = v.id
  )
  select l.id, l.note, l.scope, l.confidence, l.evidence_count,
         f.sc::real, f.vr, f.tr
    from fused f
    join live l on l.id = f.id
   order by f.sc desc, l.id
   limit greatest(1, least(coalesce(p_limit, 12), 50));
$function$;

revoke execute on function public.zad_memory_hybrid_search(uuid, text, extensions.vector, integer, uuid)
  from public, anon, authenticated;
grant execute on function public.zad_memory_hybrid_search(uuid, text, extensions.vector, integer, uuid)
  to service_role;
