export function outcomeWhy(
  alias: string,
  o: {
    offered: number;
    accepted: number;
    done: number;
    medianMinutesToDone: number | null;
  },
): string | null {
  if (o.offered < 3) {
    return null;
  }

  const rate = Math.round((100 * o.done) / o.offered);

  if (rate < 50) {
    return null;
  }

  if (o.medianMinutesToDone !== null) {
    return `${alias} خلّص ${o.done} من ${o.offered} طلبات آخر شهر، في حوالي ${
      Math.round(o.medianMinutesToDone)
    } دقيقة`;
  }

  return `${alias} خلّص ${o.done} من ${o.offered} طلبات آخر شهر`;
}
