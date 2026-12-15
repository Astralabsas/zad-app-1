-- ZAD_PLAN 4.5: نسبة القبول والتصحيح لكل نوع، مجمّعة بالليلة (من غير ids). بتتكتب لما التقييم الليلي يخلص.
-- Rollback: alter table public.zad_eval_nights drop column accept_metrics;
alter table public.zad_eval_nights add column if not exists accept_metrics jsonb;
