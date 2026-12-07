// هل الحساب ده قاصر؟ نفس تعريف قيود الرؤية في الداتابيز (zad_is_minor_user، 20261128190000).
// العقل بيقرا بـservice role فالـRLS مابيحميش، ولازم الكود يسأل بنفسه. الفحص لو فشل = قاصر.
type RpcClient = {
  rpc: (fn: string, args: Record<string, unknown>) => PromiseLike<{ data: unknown; error: unknown }>;
};

export async function isMinorAccount(sb: unknown, userId: string, familyRole?: string | null): Promise<boolean> {
  if (familyRole === "child") return true;
  try {
    const { data, error } = await (sb as RpcClient).rpc("zad_is_minor_user", { p_who: userId });
    return !!error || data === true;
  } catch {
    return true;
  }
}
