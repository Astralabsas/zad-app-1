// كيبورد الطلبات للعيلة - بدون أي I/O
// كل حاجة هنا نقيّة (pure)

// كيبورد إينلاين بزرارين: هعملها / مش هقدر
export function errandKeyboard(id: string): {
  inline_keyboard: { text: string; callback_data: string }[][];
} {
  // لو الـ id فاضي، مش هنجري
  if (id.length === 0) {
    throw new Error("id فاضي");
  }

  // نبني الـ callback_data ونقيس حجمه بالبايت
  const enc = new TextEncoder();
  const acceptData = `er:${id}:a`;
  const declineData = `er:${id}:d`;

  // حد تيليجرام 64 بايت
  if (enc.encode(acceptData).length > 64) {
    throw new Error("callback_data أكبر من 64 بايت");
  }
  if (enc.encode(declineData).length > 64) {
    throw new Error("callback_data أكبر من 64 بايت");
  }

  return {
    inline_keyboard: [
      [
        { text: "هعملها", callback_data: acceptData },
        { text: "مش هقدر", callback_data: declineData },
      ],
    ],
  };
}

// نحلل الـ callback_data اللي جاي من تيليجرام: er:<id>:a|d بالظبط، وإلا null.
export function parseErrandCallback(
  data: string,
): { id: string; accept: boolean } | null {
  const m = /^er:([^:]+):([ad])$/.exec(data);
  return m ? { id: m[1], accept: m[2] === "a" } : null;
}
