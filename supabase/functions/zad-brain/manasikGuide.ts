export type ManasikKind = "umrah" | "hajj";

export const MANASIK_STEPS: Readonly<Record<ManasikKind, ReadonlyArray<{ title: string; body: string }>>> = {
  umrah: [
    {
      title: "الإحرام",
      body: "قبل ما تعدّي الميقات، النية والتلبية. لو جاي بالطيارة جهّز نفسك قبل الميقات، مش بعد النزول في جدة.",
    },
    {
      title: "الطواف",
      body: "٧ أشواط حوالين الكعبة، من الحجر الأسود وتنتهي عنده، والكعبة على شمالك.",
    },
    {
      title: "ركعتين بعد الطواف",
      body: "خلف مقام إبراهيم لو فيه مكان، أو في أي مكان في الحرم.",
    },
    {
      title: "السعي",
      body: "٧ أشواط بين الصفا والمروة، من الصفا للمروة شوط والرجوع شوط، وتنتهي عند المروة.",
    },
    {
      title: "الحلق أو التقصير",
      body: "للراجل حلق أو تقصير، وللست تقصير بس. وبكده تتحلل من الإحرام.",
    },
  ],
  hajj: [
    {
      title: "٨ ذو الحجة",
      body: "الإحرام بالحج والمبيت في منى.",
    },
    {
      title: "٩ ذو الحجة",
      body: "الوقوف بعرفة لحد المغرب، وهو ركن الحج الأعظم.",
    },
    {
      title: "ليلة ١٠",
      body: "المبيت في مزدلفة وجمع الحصى.",
    },
    {
      title: "١٠ ذو الحجة",
      body: "رمي جمرة العقبة، والهدي لو عليك، والحلق أو التقصير، وطواف الإفاضة والسعي.",
    },
    {
      title: "١١ و١٢ ذو الحجة",
      body: "المبيت في منى ورمي الجمرات التلاتة كل يوم. واللي يتأخر يكمّل ١٣.",
    },
    {
      title: "قبل السفر",
      body: "طواف الوداع.",
    },
  ],
};

export function manasikStep(input: Record<string, unknown>): string {
  const kind = input.kind as ManasikKind;
  if (kind !== "umrah" && kind !== "hajj") {
    return "مرفوض: عمرة ولا حج؟";
  }

  const steps = MANASIK_STEPS[kind];
  const n = steps.length;
  const finalLine = "لو عندك عذر أو حالة خاصة، اسأل مرشد الحملة أو دار الإفتاء.";

  if (input.step === "all") {
    const lines = steps.map((s, i) => `${i + 1}. ${s.title}: ${s.body}`);
    return [...lines, finalLine].join("\n");
  }

  const step = input.step === undefined ? 1 : Number(input.step);

  if (!Number.isInteger(step) || step < 1 || step > n) {
    return `مرفوض: الخطوات من 1 لـ${n}.`;
  }

  const { title, body } = steps[step - 1];
  const kindName = kind === "umrah" ? "العمرة" : "الحج";
  const header = `${kindName}، خطوة ${step} من ${n}: ${title}`;
  const footer = step === n ? "تقبّل الله." : "لما تخلص قولي «اللي بعده».";

  return [header, body, footer, finalLine].join("\n");
}

// النص متطبّع (ة ⇒ ه). «(?![ء-ي])» عشان «الحجم» ماتتحسبش حج.
export const MANASIK_INTENT =
  /مناسك|(خطوات|طريقه) (ال)?(عمره|حج)(?![ء-ي])|(ازاي|كيف) [انب]\S* (ال)?(عمره|حج)(?![ء-ي])|(ازاي|كيف) [انب]\S*عتمر/;
