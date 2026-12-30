-- Way back from 20261234230000_analysis_view.sql. A read only function: nothing to restore.
-- The app shows the page from its own cached expenses when the function is missing.
drop function if exists public.zad_view_analysis(integer);
