// 4.15: أداة month_end (قراية بس) خلف ZAD_MONTH_END.
export const monthEndEnabled = (): boolean => Deno.env.get("ZAD_MONTH_END") === "1";
export const MONTH_END_INTENT = /آخر (الشهر|الراتب)|اخر (الشهر|الراتب)|(الفلوس|فلوسي|راتبي|الراتب|الرصيد).{0,20}(هتكفي|هيكفي|تكفي|يكفي)|هل (يكفي|تكفي) (راتبي|الفلوس|الرصيد)/;
