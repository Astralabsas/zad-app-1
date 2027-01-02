// m4.5 pass 3: executeTool case bodies moved verbatim out of index.ts (no behavior change).
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import type { AuditScope } from "./audit.ts";
import type { RunContext } from "./validators.ts";
import type { ToolDeps } from "./execDeps.ts";
import { medicineHolder, memberNoticeNames, tellMemberMedicineAdded, whoQuestion } from "./familyMedicine.ts";
import { itemKey, normalizeDoseTimes, matchMedicineByName, medicineLabel, medicinesOfPerson, normalizeForPerson, pharmacyIsRecurring, localNowContext } from "./shared.ts";
import { familyMedicineCandidates } from "../_shared/familyMembers.ts";
import { pickPantryMatch, staleEmptyOtherUnitRows, type PantryRow } from "./pantryMatch.ts";
import { consumeReply, matchConsumeRow, openedNote, openedOnlyReply, openOnly, quantityAfter, usedInRowUnits, type ConsumeRow } from "./consumeItem.ts";
import { recordAction } from "./audit.ts";
import { forModel } from "./receipts.ts";
import { commitIntent, DUPLICATE_REPLY, refusalText } from "./commitIntent.ts";
import { isServiceLine } from "./serviceLine.ts";
import { listWhatRanOut } from "./ranOut.ts";
import { pushToDevice, pushToTelegram } from "./push.ts";
import { inventoryOwnerFilter, pickInventoryRow } from "./inventoryRow.ts";
import { householdFamilyId, householdFilter } from "../_shared/household.ts";
import { proactiveTurn, recordConversation } from "../_shared/conversationLog.ts";
import { pharmacyUnit } from "./pharmacyUnit.ts";
import { rowToRestock, tickQuantity, tickStockedKey, type StockRow } from "./tickRestock.ts";

/** Returns undefined when `name` is not one of this file's tools. */
export async function execInventoryPharmacy(name: string, sb: SupabaseClient, userId: string, input: any, snap: any, ctx: RunContext, scope: AuditScope, deps: ToolDeps): Promise<string | undefined> {
  const { householdName, tickBoughtLine, addLinesThroughDoor } = deps;
  switch (name) {
    case "consume_item": {
      // «شربنا ٣ مية» (خطة المخزن الواعي ٢، consumeItem.ts): طرح من مخزن البيت + قراية للتعلّم.
      const said = String(input.item_name ?? "").trim();
      const houseFamily = await householdFamilyId(sb, userId);
      const { data: house, error: houseErr } = await sb.from("zad_inventory")
        .select("id,user_id,item_name,quantity,unit,created_at")
        .or(householdFilter(userId, houseFamily)).limit(500);
      if (houseErr) return `مرفوض: معرفتش أقرا المخزون (${houseErr.message})`;
      const rows = (house ?? []) as Array<ConsumeRow & { user_id: string }>;
      const match = matchConsumeRow(rows.filter((r) => r.user_id === userId), said) ?? matchConsumeRow(rows, said);
      if (!match) return `مرفوض: «${said}» مش في مخزون البيت — اسأل العميل لو عايز يضيفه.`;
      if ("ambiguous" in match) {
        return `مرفوض: «${said}» ممكن يكون: ${match.ambiguous.join("، ")} — اسأل العميل أنهي واحد ونادي تاني بالاسم.`;
      }
      const row = match.row;
      const before = Math.max(0, Number(row.quantity) || 0);
      if (before <= 0) return `«${row.item_name}» متسجل خلصان أصلاً — مفيش حاجة تتطرح.`;
      // «فتحنا علبة لبن» (خطة المخزن ٣، 20261114220000): عمرها بعد الفتح بيتحسب في التريجر من اسمها.
      const opened = input.opened === true;
      // قرار المالك ١٤/١١: العلبة المفتوحة لسه في التلاجة وبتتعد — الفتح لوحده مابينقصش العدد. الموديل كان بيبعت
      // amount 1 لـ«فتحنا علبة لبن»، فلو الرسالة فتح من غير فعل استعمال الكمية صفر مهما بعت.
      const used = opened && openOnly(ctx.said) ? 0 : usedInRowUnits(Number(input.amount) || 0, input.unit, row.item_name);
      // الطرح نفسه في الباب (م٢.٥): بيقف عند صفر على الكمية المقفولة وقت الكتابة، مش على اللي اتقرت فوق.
      const done = await commitIntent(sb, userId, scope, name, input, "inventory.consumed", {
        item_id: row.id, amount: used, ...(opened ? { opened: true } : {}),
      });
      if (!done.ok) return refusalText(done.reason);
      if (done.duplicate) return DUPLICATE_REPLY;
      const after = done.after ?? quantityAfter(before, used);
      // عمر العلبة بعد الفتح بيتحسب في التريجر، فبيتقري بعد الكتابة.
      const { data: written } = await sb.from("zad_inventory").select("id,quantity,opened_at,opened_life_days")
        .eq("id", row.id).maybeSingle();
      ctx.mutationCount++;
      ctx.mutations.push({ tool: name, old: before, new: { item: row.item_name, qty: after } });
      await recordAction(sb, userId, scope, {
        tool: name, input, table: "zad_inventory", targetId: row.id,
        previous: { quantity: row.quantity }, next: written ?? { id: row.id, quantity: after },
      });
      // المعدل متربط بصاحب الصف (نفس add_inventory_item)، فالقراية باسمه حتى لو اللي استهلك فرد تاني.
      // فتح من غير استعمال مش قراية جديدة.
      const { data: obs, error: obsErr } = used <= 0 ? { data: null, error: null } : await sb.rpc("zad_record_observation", {
        p_user: row.user_id ?? userId, p_item: row.item_name, p_qty: after, p_source: "chat_consume",
      });
      if (obsErr) {
        console.error("zad_record_observation failed:", obsErr.message);
      } else {
        ctx.observations.push({
          item: row.item_name, qty: after,
          samples: (obs as any)?.samples ?? 0, rateKnown: (obs as any)?.rate_known === true,
        });
      }
      const lifeRaw = Number((written as { opened_life_days?: number | null } | null)?.opened_life_days);
      const life = Number.isFinite(lifeRaw) && lifeRaw > 0 ? lifeRaw : null;
      if (opened && used <= 0) return openedOnlyReply(row.item_name, row.unit, after, life);
      const reply = consumeReply(row.item_name, row.unit, before, after, input.dish ? String(input.dish).trim() : null);
      const listed = after <= 0 ? await listWhatRanOut(sb, userId, scope, name, input, row.item_name, addLinesThroughDoor) : null;
      const answer = listed ? `${reply} ونزّلته على قايمة الشرا.` : reply;
      return opened ? `${answer}${openedNote(row.item_name, life)}` : answer;
    }
    case "add_inventory_item": {
      const itemName = await householdName(sb, userId, String(input.item_name).trim());
      const unit = input.unit ? String(input.unit).trim() : null;
      // نفس الصنف موجود في مخزن البيت؟ يتزوّد بدل صف تاني جنبه («بلح» مرتين، pantryMatch.ts).
      // صف العميل نفسه الأول، وبعده صف العيلة: «اشتريت لبن» من الأب بيزوّد لبن البيت اللي
      // الأم ضافته، مش صف لبن تاني باسمه. «تراجع» بيعرف البيت (20261011160000).
      const houseFamily = await householdFamilyId(sb, userId);
      const { data: own, error: ownErr } = await sb.from("zad_inventory")
        .select("id,user_id,item_name,quantity,unit,category,expiry_date,created_at")
        .or(householdFilter(userId, houseFamily)).limit(500);
      if (ownErr) console.error("[add_inventory_item] pantry lookup failed:", ownErr.message);
      type HouseRow = PantryRow & { user_id: string; category: string | null; expiry_date: string | null };
      const houseRows = (own ?? []) as HouseRow[];
      const existing = pickPantryMatch(houseRows.filter((r) => r.user_id === userId), itemName, unit) ??
        pickPantryMatch(houseRows, itemName, unit);
      if (existing && ctx.counts[tickStockedKey(existing.id)]) {
        return `"${existing.item_name}" اتزود خلاص مع شطب قايمة التسوق — ماتزودش تاني.`;
      }
      if (existing) {
        const previous = { quantity: existing.quantity, category: existing.category, expiry_date: existing.expiry_date };
        // التزويد من الباب (م٢.٥): inventory.added على نفس الصف بـitem_id، والجمع على الكمية المقفولة وقت الكتابة.
        const merged = await commitIntent(sb, userId, scope, name, input, "inventory.added", {
          item_id: existing.id, item_name: existing.item_name, quantity: Number(input.quantity),
          category: input.category ? String(input.category).trim() : null,
          ...(input.expiry_date ? { expiry_date: input.expiry_date } : {}),
        });
        if (!merged.ok) return refusalText(merged.reason);
        if (merged.duplicate) return DUPLICATE_REPLY;
        const total = merged.after ?? Math.max(existing.quantity ?? 0, 0) + Number(input.quantity);
        ctx.mutationCount++;
        ctx.mutations.push({ tool: name, old: existing.quantity, new: { item: existing.item_name, qty: total } });
        await recordAction(sb, userId, scope, {
          tool: name, input, table: "zad_inventory", targetId: existing.id,
          previous, next: {
            id: existing.id, item_name: existing.item_name, quantity: total,
            category: existing.category ?? (input.category ? String(input.category).trim() : null),
            expiry_date: input.expiry_date ?? existing.expiry_date,
          },
        });
        // معدل الاستهلاك متربط بصاحب الصف (zad_consumption.user_id = zad_inventory.user_id في
        // «هيخلص إمتى؟»)، فالملاحظة باسم صاحب الصف حتى لو اللي اشترى فرد تاني.
        const { error: obsErr } = await sb.rpc("zad_record_observation", {
          p_user: existing.user_id ?? userId, p_item: existing.item_name, p_qty: total, p_source: "chat_add",
        });
        if (obsErr) console.error("zad_record_observation failed:", obsErr.message);
        const tickedMerge = await tickBoughtLine(sb, userId, houseFamily, existing.item_name, scope);
        return `"${existing.item_name}" كان موجود في المخزون — زوّدته ${input.quantity}، بقى ${total}${existing.unit ? ` ${existing.unit}` : ""}` +
          (tickedMerge ? ` — واتشطب "${tickedMerge}" من قايمة التسوق` : "");
      }
      // «باذنجان ٠ قطعة» جنب «باذنجان ٢ كجم»: الصف الفاضي بوحدة تانية بيتمسح من الباب قبل الجديد.
      for (const stale of staleEmptyOtherUnitRows(houseRows.filter((r) => r.user_id === userId), itemName, unit)) {
        await commitIntent(sb, userId, scope, `${name}:cleanup`, { item_id: stale.id }, "inventory.deleted", { item_id: stale.id });
      }
      // صف جديد من الباب (م٢.٥).
      const added = await commitIntent(sb, userId, scope, name, input, "inventory.added", {
        item_name: itemName, quantity: input.quantity, unit: unit ?? "حبة",
        category: input.category ? String(input.category).trim() : null,
        ...(input.expiry_date ? { expiry_date: input.expiry_date } : {}),
      });
      if (!added.ok) return refusalText(added.reason);
      if (added.duplicate) return DUPLICATE_REPLY;
      const newRow = { id: added.rowId, item_name: itemName, quantity: added.after ?? input.quantity };
      ctx.mutationCount++;
      ctx.mutations.push({ tool: name, old: null, new: { item: itemName, qty: input.quantity } });
      await recordAction(sb, userId, scope, {
        tool: name, input, table: "zad_inventory", targetId: newRow.id,
        previous: null, next: newRow,
      });
      const tickedNew = await tickBoughtLine(sb, userId, houseFamily, itemName, scope);
      const tickedNote = tickedNew ? ` — واتشطب "${tickedNew}" من قايمة التسوق` : "";
      // نفس السبب اللي في update_inventory_qty بالظبط: أي كمية معروفة هي بيانات تعلّم
      // مجانية لمعدل الاستهلاك، والتسجيل هنا غير مشروط مش أداة منفصلة الموديل ممكن
      // ينساها.
      const { data: obs, error: obsErr } = await sb.rpc("zad_record_observation", {
        p_user: userId, p_item: itemName, p_qty: input.quantity, p_source: "chat_add",
      });
      if (obsErr) {
        console.error("zad_record_observation failed:", obsErr.message);
        return `اتضاف "${itemName}" (${input.quantity}) للمخزون${tickedNote}`;
      }
      ctx.observations.push({
        item: itemName, qty: input.quantity,
        samples: (obs as any)?.samples ?? 0, rateKnown: (obs as any)?.rate_known === true,
      });
      return `اتضاف "${itemName}" (${input.quantity}) للمخزون${tickedNote}`;
    }
    case "delete_inventory_item": {
      const itemName = String(input.item_name).trim();
      // Task 30 — نفس منطق update_inventory_qty: المطابقة بـfamily_id لو العميل في
      // عيلة، عشان يقدر يحذف صنف عضو تاني ضافه من المخزون المشترك.
      const { data: fam } = await sb.from("family_members").select("family_id").eq("user_id", userId).eq("is_home", true).maybeSingle();
      const familyId = (fam as { family_id: string } | null)?.family_id ?? null;
      const { data: candidates } = await sb.from("zad_inventory").select("*")
        .eq("item_name", itemName).or(inventoryOwnerFilter(userId, familyId));
      const before = pickInventoryRow(candidates as any[], userId, familyId);
      if (!before) return `مرفوض: مفيش صنف اسمه "${itemName}" في المخزون.`;
      // من الباب (م٢.٥): الحدث شايل الصف كامل، وتريجر zad_trash بيحفظه للتراجع.
      const gone = await commitIntent(sb, userId, scope, name, input, "inventory.deleted", { item_id: before.id });
      if (!gone.ok) return refusalText(gone.reason);
      if (gone.duplicate) return DUPLICATE_REPLY;
      ctx.mutationCount++;
      ctx.mutations.push({ tool: name, old: before, new: null });
      await recordAction(sb, userId, scope, { tool: name, input, table: "zad_inventory", targetId: before.id, previous: before, next: null });
      return `اتحذف "${itemName}" من المخزون`;
    }
    case "add_pharmacy_item": {
      const medName = String(input.name).trim();
      // سطر فاتورة مش دوا (serviceLine.ts): «توصيل منزلي داخل 600» اتسجل دوا عند المالك ٢٨/١٠.
      if (isServiceLine(medName)) {
        return `مرفوض: «${medName.slice(0, 60)}» سطر رسوم أو توصيل أو حساب في الفاتورة، مش دوا — ماتسجلوش، وماتسألش عن ميعاده.`;
      }
      const doseTimes = normalizeDoseTimes(input.dose_times, input.times_explicit);

      // Idempotent by (user, medicine name). On 2026-08-15 this account held six pharmacy
      // rows for two medicines — "اجمانتين" and "سبروفار" written three times each inside
      // six minutes (01:24:24, 01:24:50, 01:27:01, 01:30:23), matching the exact minutes
      // the Telegram bot was answering "تعذر تنفيذ الطلب". The turn failed, so the
      // customer retried, and each retry inserted the medicine again. That is not just an
      // untidy list: duplicate rows mean duplicate dose alarms, which is why the phone
      // showed "موعد الدواء" for اجمانتين twice in the same notification shade.
      //
      // Re-adding a medicine the customer already has is a correction, not a second
      // medicine. Fill in whatever the new call knows and leave the rest alone.
      // نفس الدوا لشخصين (ليا ولماما) دوايين مش تكرار — المفتاح الاسم + لمين.
      // «لماما» وماما فرد في العيلة وموافقة على المتابعة ⇒ صيدليتها هي (familyMedicine.ts، قرار المالك ١٣/١١).
      const ask = await whoQuestion(sb, userId, input, ctx.said);
      if (ask) return `مرفوض: ${ask} ماتخمنش: اسأل العميل، ونادي الأداة تاني بـfor_person (لو ليه هو ابعت "أنا").`;
      const holder = await medicineHolder(sb, userId, input);
      if ("refused" in holder) return `مرفوض: ${holder.refused}`;
      const medOwner = holder.ownerId;
      const forPerson = holder.forPerson;
      const forMember = holder.memberName ? ` في صيدلية ${holder.memberName}` : "";
      const { data: existingMeds } = await sb.from("zad_pharmacy_items")
        .select("id,name,dosage,dose_times,remaining_quantity,units_per_dose,for_person")
        .eq("user_id", medOwner);
      const medKey = itemKey(medName);
      const dupe = (existingMeds ?? []).find(
        (row: { name: string; for_person: string | null }) =>
          (row.name.trim().toLowerCase() === medName.toLowerCase() || itemKey(row.name) === medKey) &&
          // Rows saved before names were unified («أمي») still match «ماما».
          (normalizeForPerson(row.for_person) ?? "").toLowerCase() === (forPerson ?? "").toLowerCase(),
      ) as { id: string; dosage: string | null; dose_times: string | null; units_per_dose: number | null } | undefined;

      if (dupe) {
        const patch: Record<string, unknown> = {};
        if (doseTimes && doseTimes !== dupe.dose_times) patch.dose_times = doseTimes;
        const nextDosage = input.dosage != null ? String(input.dosage).trim() : "";
        if (nextDosage && nextDosage !== (dupe.dosage ?? "").trim()) patch.dosage = nextDosage;
        if (input.quantity != null) patch.remaining_quantity = input.quantity;
        if (input.units_per_dose !== undefined && input.units_per_dose !== dupe.units_per_dose) patch.units_per_dose = input.units_per_dose;
        if (typeof input.is_recurring === "boolean") patch.is_recurring = input.is_recurring;
        const dupeEndsOn = await courseEndsOn(sb, medOwner, input.course_days);
        if (dupeEndsOn) {
          patch.course_ends_on = dupeEndsOn;
          patch.is_recurring = false;
        }
        if (Object.keys(patch).length > 0) {
          // من الباب (م٢.٥): الصف ممكن يكون في صيدلية فرد موافق، والباب بيتأكد من الموافقة بنفسه.
          const u = await commitIntent(sb, userId, scope, name, input, "pharmacy.updated", { item_id: dupe.id, patch });
          if (!u.ok) return refusalText(u.reason);
          if (u.duplicate) return DUPLICATE_REPLY;
          const next = { id: dupe.id, name: medName, dose_times: (u.payload.after as { dose_times?: string | null } | undefined)?.dose_times ?? null };
          ctx.mutationCount++;
          ctx.mutations.push({ tool: name, old: dupe, new: next });
          await recordAction(sb, userId, scope, {
            tool: name, input, table: "zad_pharmacy_items", targetId: dupe.id,
            previous: dupe, next,
          });
          return `"${medName}" كان مسجل أصلاً${forMember || " عندك"} — حدّثت بياناته بدل ما أضيفه تاني`;
        }
        return `"${medName}" مسجل خلاص بنفس البيانات${forMember || " عندك"} — مضفتش نسخة تانية`;
      }

      const normalizedUnit = pharmacyUnit(input.unit);

      // من الباب (م٢.٥). العدد في اليوم بيتحسب في الباب من المواعيد لو موجودة، مش من عدّ الموديل: الاتنين كانوا
      // ممكن يختلفوا (٣ مواعيد وdaily_dose_count 2)، وكل «يكفي كام يوم» على التلفون بيقسم على الرقم ده.
      const recurring = pharmacyIsRecurring(input);
      const made = await commitIntent(sb, userId, scope, name, input, "pharmacy.added", {
        owner_id: medOwner,
        name: medName,
        dosage: input.dosage ? String(input.dosage).trim() : null,
        daily_dose_count: input.daily_dose_count ?? 1,
        ...(input.units_per_dose === undefined ? {} : { units_per_dose: input.units_per_dose }),
        dose_times: doseTimes,
        unit: normalizedUnit,
        remaining_quantity: input.quantity ?? 1,
        category: input.category ?? "عام",
        for_person: forPerson,
        ...(recurring == null ? {} : { is_recurring: recurring }),
      });
      if (!made.ok) return refusalText(made.reason);
      if (made.duplicate) return DUPLICATE_REPLY;
      // «لمدة ٥ أيام» ساعة الإضافة: الباب بيقبل course_ends_on في التعديل بس، فبيتكتب بعد الإضافة على طول.
      const addEndsOn = await courseEndsOn(sb, medOwner, input.course_days);
      if (addEndsOn && made.rowId) {
        const c = await commitIntent(sb, userId, scope, name, input, "pharmacy.updated", {
          item_id: made.rowId, patch: { course_ends_on: addEndsOn, is_recurring: false },
        });
        if (!c.ok) console.error("course end after add failed:", c.reason);
      }
      const newRow = { id: made.rowId, name: medName, dose_times: doseTimes };
      ctx.mutationCount++;
      ctx.mutations.push({ tool: name, old: null, new: { name: medName, dose_times: doseTimes } });
      await recordAction(sb, userId, scope, {
        tool: name, input, table: "zad_pharmacy_items", targetId: newRow.id,
        previous: null, next: newRow,
      });
      // مفيش AlarmManager على السيرفر — المنبهات بتتفعّل لما التطبيق يعمل sync ويلاقي
      // الدواء الجديد (نفس آلية PharmacyReminderScheduler).
      const prnHint = recurring == null && !doseTimes
        ? " اسأله بهدوء لو الدوا ده يومي بانتظام ولا عند اللزوم بس قبل ما تفترض تكراره."
        : "";
      // السؤال مرة واحدة، ساعة التسجيل. الكريم بيتسجل صفر من الداتابيز، فمابيتسألش عليه.
      // shortcut: the column is NOT NULL DEFAULT 1, so only this reply knows the count was never said; a nullable
      // column (migration) when later surfaces must know it too.
      const sizeHint = ((made.payload.after as { units_per_dose?: number | null } | undefined)?.units_per_dose == null
        ? " اسأله مرة واحدة بياخد كام في المرة (قرص؟ قرصين؟)، ولما يرد نادِ update_pharmacy_item بـunits_per_dose. لحد ما يرد ماتقولش بيكفي كام يوم."
        : "") +
        (input.quantity == null ? " الكمية اللي عنده ماتقالتش: ماتقولش فاضل كام ولا بيكفي كام يوم ولا إنه قرب يخلص." : "");
      if (holder.memberName) {
        const notice = memberNoticeNames(input.member_notice, medName);
        if (notice) {
          if (notice.names.length === 1 && notice.names[0] === medName && !doseTimes) notice.untimed.push(medName);
          await tellMemberMedicineAdded(sb, medOwner, userId, notice.names, notice.untimed, {
            recordConversation, proactiveTurn,
            pushToTelegram: (u, t, b) => pushToTelegram(u, t, b),
            pushToDevice: (c, u, t, b) => pushToDevice(c, u, t, b),
          });
        }
        return `اتسجل "${medName}"${forMember} — التذكير هيروح لـ${holder.memberName}، ولو جرعة فاتت هبلغك.` +
          (doseTimes ? ` المواعيد: ${doseTimes}.` : notice ? ` مواعيده لسه — سألت ${holder.memberName} عليها.` : " من غير مواعيد لسه، فمفيش تذكير لحد ما تتحدد.") +
          forModel((doseTimes || notice ? "" : "ماتخترعش ميعاد.") + prnHint + sizeHint);
      }
      return doseTimes
        ? `اتسجل "${medName}" — المواعيد: ${doseTimes}. التذكير هيشتغل بعد أول فتح للتطبيق.${forModel(sizeHint)}`
        : `اتسجل "${medName}" في الصيدلية — من غير مواعيد ومفيش تذكير.${forModel(`لو بياخده بانتظام اسأله الساعة كام، وماتخترعش ميعاد.${prnHint}${sizeHint}`)}`;
    }
    case "update_pharmacy_item": {
      const spokenRaw = String(input.name ?? "").trim();
      const spoken = spokenRaw.toLowerCase();
      const spokenKey = itemKey(spokenRaw);
      const matchesMedName = (row: any) => {
        const n = String(row.name ?? "").trim().toLowerCase();
        const k = itemKey(String(row.name ?? ""));
        return n.includes(spoken) || spoken.includes(n) || (!!spokenKey && (k.includes(spokenKey) || spokenKey.includes(k)));
      };

      const hasForPerson = typeof input.for_person === "string" && input.for_person.trim() !== "";
      const hasForMemberId = typeof input.for_member_id === "string" && input.for_member_id.trim() !== "";
      const saidForSelf = hasForPerson && normalizeForPerson(input.for_person) === null && !hasForMemberId;

      // «الدوا ده لماما» من غير تعديل تاني = نقل الدوا لصاحبه. باب pharmacy.updated مابيقبلش for_person،
      // فبيعدّي من pharmacy.item_saved. shortcut: صفوف العميل نفسه بس (شرط الباب)، ومش صيدلية الفرد.
      if (hasForPerson && ["dosage", "remaining_quantity", "units_per_dose", "is_recurring", "dose_times", "daily_dose_count"].every((k) => input[k] === undefined)) {
        const person = normalizeForPerson(input.for_person);
        const { data: items } = await sb.from("zad_pharmacy_items").select("*").eq("user_id", userId);
        const named = ((items ?? []) as any[]).filter(matchesMedName);
        const theirs = named.find((row) => normalizeForPerson(row.for_person) === person);
        if (theirs) return `"${theirs.name}" مسجل أصلاً ${person ? `لـ${person}` : "ليك"}`;
        if (named.length === 0) return `مرفوض: مفيش دواء اسمه "${input.name}" في قايمة العميل.`;
        if (named.length > 1) return `مرفوض: "${input.name}" مسجل أكتر من مرة — اسأل العميل يقصد أنهي واحد.`;
        const before = named[0];
        const u = await commitIntent(sb, userId, scope, name, input, "pharmacy.item_saved", { id: before.id, name: before.name, for_person: person });
        if (!u.ok) return refusalText(u.reason);
        if (u.duplicate) return DUPLICATE_REPLY;
        const next = { ...before, for_person: person };
        ctx.mutationCount++;
        ctx.mutations.push({ tool: name, old: before, new: next });
        await recordAction(sb, userId, scope, { tool: name, input, table: "zad_pharmacy_items", targetId: before.id, previous: before, next });
        return `"${before.name}" اتسجل ${person ? `لـ${person}` : "ليك"}`;
      }

      let hits: any[] = [];
      if (saidForSelf) {
        const { data: items } = await sb.from("zad_pharmacy_items").select("*").eq("user_id", userId);
        hits = ((items ?? []) as any[])
          .filter((row) => !normalizeForPerson(row.for_person) && matchesMedName(row));
      } else if (hasForPerson || hasForMemberId) {
        const holder = await medicineHolder(sb, userId, input);
        if ("refused" in holder) return `مرفوض: ${holder.refused}`;
        if (holder.ownerId !== userId) {
          const [memberRes, callerRes, personRes] = await Promise.all([
            sb.from("zad_pharmacy_items").select("*").eq("user_id", holder.ownerId),
            sb.from("zad_pharmacy_items").select("*").eq("user_id", userId),
            sb.from("zad_persons").select("id").eq("linked_user_id", holder.ownerId).is("archived_at", null),
          ]);
          const memberHits = ((memberRes.data ?? []) as any[])
            .filter((row) => !normalizeForPerson(row.for_person) && matchesMedName(row));
          if (memberHits.length > 0) {
            hits = memberHits;
          } else {
            const personIds = new Set(((personRes as { data?: Array<{ id: string }> | null })?.data ?? []).map((p) => p.id));
            const nameKeys = new Set(
              [input.for_person, holder.memberName, ...(holder.aliases ?? [])]
                .map((x) => normalizeForPerson(x))
                .filter((x): x is string => !!x)
                .map((x) => x.toLowerCase()),
            );
            const memberIdFilter = hasForMemberId ? String(input.for_member_id).trim() : null;
            hits = ((callerRes.data ?? []) as any[]).filter((row) => {
              if (!matchesMedName(row)) return false;
              if (memberIdFilter && row.family_member_id === memberIdFilter) return true;
              if (holder.memberId && row.family_member_id === holder.memberId) return true;
              if (row.person_id && personIds.has(row.person_id)) return true;
              const rowFor = (normalizeForPerson(row.for_person) ?? "").toLowerCase();
              return !!rowFor && nameKeys.has(rowFor);
            });
          }
        } else {
          const { data: items } = await sb.from("zad_pharmacy_items").select("*").eq("user_id", userId);
          const byPerson = medicinesOfPerson((items ?? []) as any[], input.for_person);
          const memberIdFilter = hasForMemberId ? String(input.for_member_id).trim() : null;
          const extraByMemberId = memberIdFilter
            ? ((items ?? []) as any[]).filter((row) => row.family_member_id === memberIdFilter)
            : [];
          const seenIds = new Set<string>();
          hits = [...byPerson, ...extraByMemberId]
            .filter((row) => {
              if (!matchesMedName(row)) return false;
              if (row.id && seenIds.has(row.id)) return false;
              if (row.id) seenIds.add(row.id);
              return true;
            });
        }
      } else {
        const { data: items } = await sb.from("zad_pharmacy_items").select("*").eq("user_id", userId);
        hits = ((items ?? []) as any[]).filter(matchesMedName);
        if (hits.length === 0) {
          const granted = (await familyMedicineCandidates(sb, userId).catch(() => [])).filter((c) => c.granted);
          if (granted.length > 0) {
            const memberItems = await Promise.all(
              granted.map(async (c) => {
                const { data } = await sb.from("zad_pharmacy_items").select("*").eq("user_id", c.userId);
                return ((data ?? []) as any[])
                  .filter((row) => !normalizeForPerson(row.for_person) && matchesMedName(row))
                  .map((row) => ({ ...row, _ownerLabel: c.name }));
              }),
            );
            hits = memberItems.flat();
          }
        }
      }

      // نفس الدوا عند شخصين: التعديل على الأول كان ممكن يغيّر مواعيد حد تاني.
      const distinctHolders = new Set(hits.map((row: any) => `${row.user_id ?? userId}:${normalizeForPerson(row.for_person) ?? ""}`));
      if (distinctHolders.size > 1) {
        const labels = hits.map((row: any) => medicineLabel({ name: row.name, for_person: row.for_person ?? row._ownerLabel }));
        return `مرفوض: "${input.name}" مسجل لأكتر من شخص (${labels.join("، ")}) — اسأل العميل يقصد بتاع مين وابعت for_person.`;
      }
      const before = hits[0];
      if (!before) return `مرفوض: مفيش دواء اسمه "${input.name}" في قايمة العميل.`;
      const patch: Record<string, unknown> = {};
      if (input.dosage !== undefined) patch.dosage = String(input.dosage).trim();
      if (input.remaining_quantity !== undefined) patch.remaining_quantity = input.remaining_quantity;
      if (input.units_per_dose !== undefined) patch.units_per_dose = input.units_per_dose;
      if (typeof input.is_recurring === "boolean") patch.is_recurring = input.is_recurring;
      if (input.dose_times !== undefined) {
        const normalized = normalizeDoseTimes(input.dose_times, input.times_explicit);
        if (normalized === null) return `مرفوض: مواعيد الجرعات مش واضحة — اسأل العميل بياخده الساعة كام بالظبط (HH:MM)، ولو قال ساعة بالليل ابعت times_explicit=true. ماتخترعش ميعاد.`;
        patch.dose_times = normalized;
        patch.daily_dose_count = normalized.split(",").length;
      } else if (input.daily_dose_count !== undefined) {
        patch.daily_dose_count = input.daily_dose_count;
      }
      if (input.is_recurring === true) patch.course_ends_on = null;
      const endsOn = await courseEndsOn(sb, before.user_id ?? userId, input.course_days);
      if (endsOn) {
        patch.course_ends_on = endsOn;
        patch.is_recurring = false;
      }
      // من الباب (م٢.٥). العدد من المواعيد بيتحسب هناك، فمابيتبعتش معاها.
      if (patch.dose_times !== undefined) delete patch.daily_dose_count;
      const u = await commitIntent(sb, userId, scope, name, input, "pharmacy.updated", { item_id: before.id, patch });
      if (!u.ok) return refusalText(u.reason);
      if (u.duplicate) return DUPLICATE_REPLY;
      const next = (u.payload.after ?? { id: before.id, ...patch }) as Record<string, unknown>;
      ctx.mutationCount++;
      ctx.mutations.push({ tool: name, old: before, new: next });
      await recordAction(sb, userId, scope, { tool: name, input, table: "zad_pharmacy_items", targetId: before.id, previous: before, next });
      return `اتعدلت بيانات "${before.name}" ومواعيد التذكير هتتحدث بعد مزامنة التطبيق`;
    }
    case "complete_shopping_item": {
      const itemName = await householdName(sb, userId, String(input.item_name).trim());
      // قايمة البيت: الصنف ممكن يكون الفرد التاني ضافه. لو الاسم متكرر (كل واحد ضافه)، صف العميل
      // الأول — نفس اختيار المخزن (inventoryRow.ts). maybeSingle على اسم متكرر كان بيرجّع «مش موجود».
      const familyId = await householdFamilyId(sb, userId);
      const { data: open } = await sb.from("zad_shopping_list").select("*").or(householdFilter(userId, familyId)).eq("item_name", itemName).eq("is_purchased", false);
      const before = pickInventoryRow(open as any[], userId, familyId);
      if (!before) return `مرفوض: "${itemName}" مش موجود في قائمة التسوق المفتوحة.`;
      // الشطب = اتشرى: المخزن بيتزود زي التطبيق (tickRestock.ts)، والسطر بيتختم عشان الفاتورة اللي بعده
      // ماتزودش تاني (20261208000200).
      const { data: stock, error: stockErr } = await sb.from("zad_inventory")
        .select("id,user_id,item_name,quantity").or(householdFilter(userId, familyId)).limit(500);
      if (stockErr) console.error("[complete_shopping_item] pantry lookup failed:", stockErr.message);
      const shelf = rowToRestock((stock ?? []) as StockRow[], before.item_name);
      const ticked = await commitIntent(sb, userId, scope, name, input, "shopping.completed", { item_id: before.id, ...(shelf ? { stocked: true } : {}) });
      if (!ticked.ok) return refusalText(ticked.reason);
      if (ticked.duplicate) return DUPLICATE_REPLY;
      const after = { id: before.id, is_purchased: true };
      ctx.mutationCount++;
      ctx.mutations.push({ tool: name, old: before, new: after });
      await recordAction(sb, userId, scope, { tool: name, input, table: "zad_shopping_list", targetId: before.id, previous: before, next: after });
      const done = `اتشطب "${itemName}" من قائمة التسوق`;
      if (!shelf) return done;
      const bought = tickQuantity(before.quantity);
      const stocked = await commitIntent(sb, userId, scope, `${name}:stock`, input, "inventory.added", {
        item_id: shelf.id, item_name: shelf.item_name, quantity: bought,
      });
      if (!stocked.ok) return `${done}، بس المخزن ماتزودش: ${refusalText(stocked.reason)}`;
      if (stocked.duplicate) return done;
      const total = stocked.after ?? Math.max(Number(shelf.quantity ?? 0), 0) + bought;
      ctx.counts[tickStockedKey(shelf.id)] = 1;
      ctx.mutations.push({ tool: name, old: shelf.quantity, new: { item: shelf.item_name, qty: total } });
      await recordAction(sb, userId, scope, {
        tool: name, input, table: "zad_inventory", targetId: shelf.id,
        previous: { quantity: shelf.quantity }, next: { id: shelf.id, item_name: shelf.item_name, quantity: total },
      });
      return `${done}، و"${shelf.item_name}" في المخزن بقى ${total}`;
    }
    case "delete_shopping_item": {
      const itemName = await householdName(sb, userId, String(input.item_name).trim());
      const familyId = await householdFamilyId(sb, userId);
      const { data: rows } = await sb.from("zad_shopping_list").select("*").or(householdFilter(userId, familyId)).eq("item_name", itemName);
      const before = pickInventoryRow(rows as any[], userId, familyId);
      if (!before) return `مرفوض: "${itemName}" مش موجود في قائمة التسوق.`;
      // من الباب (م٢.٥): الحدث شايل الصف كامل، وتريجر zad_trash بيحفظه للتراجع.
      const gone = await commitIntent(sb, userId, scope, name, input, "shopping.deleted", { item_id: before.id });
      if (!gone.ok) return refusalText(gone.reason);
      if (gone.duplicate) return DUPLICATE_REPLY;
      ctx.mutationCount++;
      ctx.mutations.push({ tool: name, old: before, new: null });
      await recordAction(sb, userId, scope, { tool: name, input, table: "zad_shopping_list", targetId: before.id, previous: before, next: null });
      return `اتحذف "${itemName}" من قائمة التسوق`;
    }
    case "set_market": {
      // من الباب (م٢.٥).
      const w = await commitIntent(sb, userId, scope, name, input, "settings.market_set", { currency: input.currency, country: input.country });
      if (!w.ok) return refusalText(w.reason);
      if (w.duplicate) return DUPLICATE_REPLY;
      ctx.mutationCount++;
      ctx.mutations.push({ tool: name, old: { currency: snap.currency, country: snap.country }, new: { currency: input.currency, country: input.country } });
      await recordAction(sb, userId, scope, {
        tool: name, input, table: "zad_users", targetId: userId,
        previous: { currency: snap.currency, country: snap.country }, next: { currency: input.currency, country: input.country },
      });
      return `اتسجل: البلد ${input.country} والعملة ${input.currency}`;
    }
    case "log_pharmacy_dose": {
      // مكافئ pharmacy_dose في بروتوكول [[ACTION]] القديم، ومرآة
      // ZadCentralBrain.markPharmacyDoseTaken على الكلاينت: سجّل الجرعة، نقّص المتبقي،
      // ولو قرّب يخلص حطه في قائمة التسوق. من غير الأداة دي كان "خدت حبة الضغط" في
      // الشات يرجع كلام بس، لأن مسار الوكيل بيسبق البروتوكول القديم ومابيقعش عليه.
      const spoken = String(input.name ?? "").trim();
      const { data: items } = await sb.from("zad_pharmacy_items")
        .select("id,name,remaining_quantity,unit,daily_dose_count,for_person,person_id").eq("user_id", userId);
      const rows = medicinesOfPerson(
        (items ?? []) as Array<{ id: string; name: string; remaining_quantity: number; unit: string | null; daily_dose_count: number | null; for_person: string | null }>,
        input.for_person,
      );
      // مطابقة صارمة: دوا واحد واضح أو مفيش. تسجيل الجرعة على الدوا الغلط غلط طبي،
      // فالتخمين ممنوع — والرد بيسمّي الأدوية المسجّلة فعلاً عشان الموديل يردّ من
      // الجدول مش من خياله (matchMedicineByName في shared.ts).
      const { item: match, ambiguous } = matchMedicineByName(rows, spoken);
      if (ambiguous) {
        return `مرفوض: "${spoken}" بيطابق أكتر من دوا (${rows.filter((r) => ambiguous.includes(r.name)).map(medicineLabel).join("، ")}) — اسأل العميل يحدد أنهي واحد بالاسم كامل وبتاع مين (for_person) قبل ما تسجّل.`;
      }
      if (!match) {
        const registered = rows.map((r) => r.name).join("، ");
        return rows.length === 0
          ? `مرفوض: مفيش أي دوا مسجّل في جدول العميل. قوله بالنص: "مفيش دواء مسجل بالاسم ده في جدولك" واعرض عليه يضيفه (add_pharmacy_item). ممنوع تخترع اسم دوا أو جرعة.`
          : `مرفوض: مفيش دواء اسمه "${spoken}" في جدول العميل. الأدوية المسجّلة: ${registered}. قوله "مفيش دواء مسجل بالاسم ده في جدولك" واعرض عليه الأسماء دي بالظبط — ممنوع تخترع اسم.`;
      }

      // من الباب (م٢.٥)، والباب بينادي zad_log_pharmacy_dose_atomic (الكاتب الوحيد للجرعات، one_writer_test).
      const dose = await commitIntent(sb, userId, scope, name, input, "pharmacy.dose_taken", {
        item_id: match.id, taken_at: new Date().toISOString(),
      });
      if (!dose.ok) {
        if (dose.reason === "dose_already_logged") return "الجرعة دي متسجلة قبل كده — الكمية ماتخصمتش تاني";
        console.error("pharmacy.dose_taken refused:", dose.reason);
        return dose.reason.startsWith("rpc:") ? "مرفوض: مقدرتش أسجل الجرعة بأمان — الكمية ماتغيرتش" : refusalText(dose.reason);
      }
      if (dose.duplicate) return "الجرعة دي متسجلة قبل كده — الكمية ماتخصمتش تاني";
      const mutation = { dose_id: dose.payload.dose_id, shopping_added: dose.payload.shopping_added === true };

      const newQty = Number(dose.after ?? match.remaining_quantity ?? 0);
      ctx.mutationCount++;
      ctx.mutations.push({ tool: name, old: match.remaining_quantity, new: newQty });
      await recordAction(sb, userId, scope, {
        tool: name, input, table: "zad_pharmacy_items", targetId: match.id,
        previous: { remaining_quantity: match.remaining_quantity },
        next: { remaining_quantity: newQty, dose_id: mutation.dose_id },
      });

      if (mutation.shopping_added === true) {
        return `اتسجلت الجرعة — فاضل ${newQty} ${match.unit ?? ""} بس، فحطيت "${match.name}" في قائمة التسوق`;
      }
      return `اتسجلت جرعة ${match.name} — فاضل ${newQty} ${match.unit ?? ""}`;
    }
    case "delete_pharmacy_item": {
      // W7 — نفس مسار DeletePharmacyItemUseCase على الكلاينت (نفس الجدول، نفس شرط
      // الملكية). البحث بالاسم مش id لنفس سبب log_pharmacy_dose فوق — الـ snapshot
      // مايدّيش الموديل أي id لأدوية الصيدلية.
      const spoken = String(input.name ?? "").trim();
      const { data: items } = await sb.from("zad_pharmacy_items").select("*").eq("user_id", userId);
      const rows = medicinesOfPerson((items ?? []) as Array<{ id: string; name: string; for_person: string | null }>, input.for_person);
      // نفس المطابقة الصارمة بتاعة log_pharmacy_dose. كانت «جزء من الاسم في أي اتجاه، وأول
      // واحد»: «مضاد» كانت بتمسح «مضاد حيوي» والعميل عنده «مضاد للالتهاب» كمان.
      const { item: match, ambiguous } = matchMedicineByName(rows, spoken);
      if (ambiguous) {
        return `مرفوض: "${spoken}" بيطابق أكتر من دوا (${rows.filter((r) => ambiguous.includes(r.name)).map(medicineLabel).join("، ")}) — اسأل العميل أنهي واحد بالاسم كامل وبتاع مين (for_person) قبل ما تحذف.`;
      }
      if (!match) {
        return rows.length === 0
          ? `مرفوض: مفيش أي دوا مسجّل في جدول العميل — مفيش حاجة تتحذف. ماتقولش إنك حذفت.`
          : `مرفوض: مفيش دواء اسمه "${spoken}" في جدول العميل. الأدوية المسجّلة: ${rows.map((r) => r.name).join("، ")}. لو قصده واحد منهم نادي تاني بالاسم ده بالظبط، ولو مش واضح اسأله — وماتقولش إنك حذفت.`;
      }
      // من الباب (م٢.٥): الحدث شايل الصف كامل، وتريجر zad_trash بيحفظه للتراجع.
      const gone = await commitIntent(sb, userId, scope, name, input, "pharmacy.deleted", { item_id: match.id });
      if (!gone.ok) return refusalText(gone.reason);
      if (gone.duplicate) return DUPLICATE_REPLY;
      ctx.mutationCount++;
      ctx.mutations.push({ tool: name, old: match, new: null });
      await recordAction(sb, userId, scope, {
        tool: name, input, table: "zad_pharmacy_items", targetId: match.id,
        previous: match, next: null,
      });
      return `اتحذف "${match.name}" من قايمة الصيدلية`;
    }

    default:
      return undefined;
  }
}

/** Last day of a course in the owner's timezone; today is day one. Null when no sane day count was said. */
export async function courseEndsOn(sb: SupabaseClient, ownerId: string, days: unknown): Promise<string | null> {
  const n = Number(days);
  if (!Number.isInteger(n) || n < 1 || n > 3650) return null;
  const { data: owner } = await sb.from("zad_users").select("timezone").eq("id", ownerId).maybeSingle();
  const today = localNowContext((owner as { timezone?: string | null } | null)?.timezone || "Africa/Cairo").date;
  return new Date(Date.parse(today) + (n - 1) * 86_400_000).toISOString().slice(0, 10);
}
