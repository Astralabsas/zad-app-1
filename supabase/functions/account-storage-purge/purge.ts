// ملفات الحسابات المتمسحة: القايمة من zad_purged_storage_objects، والمسح بالـStorage API (مش SQL).

export interface PurgedObject {
  bucket_id: string;
  name: string;
}

export interface StoragePort {
  list(): Promise<PurgedObject[]>;
  remove(bucket: string, names: string[]): Promise<{ error: string | null; removed: number }>;
}

/** بيمسح دفعة ورا دفعة لحد ما القايمة تفضى، أو دفعة ماتقدّمش حاجة (الباقي لكرون بكرة). */
export async function purgeStorage(port: StoragePort, maxBatches = 20): Promise<{ removed: number; failed: string[] }> {
  let removed = 0;
  const failed: string[] = [];
  for (let i = 0; i < maxBatches; i++) {
    const objects = await port.list();
    if (objects.length === 0) break;
    const byBucket = new Map<string, string[]>();
    for (const o of objects) byBucket.set(o.bucket_id, [...(byBucket.get(o.bucket_id) ?? []), o.name]);
    let progressed = 0;
    for (const [bucket, names] of byBucket) {
      const r = await port.remove(bucket, names);
      if (r.error) failed.push(`${bucket}: ${r.error}`);
      progressed += r.removed;
    }
    removed += progressed;
    if (progressed === 0) break;
  }
  return { removed, failed };
}
