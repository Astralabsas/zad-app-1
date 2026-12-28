#!/usr/bin/env python3
"""TikTok tools that read Arabic. Local, no network, standard library only.

  tt.py hook  hooks.txt               rank opening lines, one per line
  tt.py beats script.txt --target 35  time a script before making it, one beat per line
  tt.py caption caption.txt [--posts posts.json]   lint; --posts also catches repeats
  tt.py rank  posts.json              every post against the page's own median
  tt.py test                          self-check

posts.json is what `buffer posts list ... --output json` prints.
The hook score is a set of rules of thumb, NOT a prediction of views. Use it to throw
out weak lines, never to choose between two good ones.
"""
import json, re, statistics, sys, unicodedata

WPM = 157  # measured on the episode 5 narration (106 words in 40.5 s)
TAG = re.compile(r"#\w+")
EMOJI = re.compile("[\U0001F000-\U0001FAFF\u2600-\u27BF]")
FOLD = str.maketrans("أإآٱىة٠١٢٣٤٥٦٧٨٩", "اااايه0123456789")

NUMBERS = "نص ربع ثلث اثنين ثلاثه ثلاث اربعه اربع خمسه خمس سته ست سبعه سبع ثمانيه ثمان تسعه تسع عشره عشر عشرين ثلاثين اربعين خمسين ميه مئه ميتين الف الفين مليون خمسميه ريال ريالات هلله اسبوع اسبوعين شهرين يومين مرتين ضعف نصف سعر سعرين دفعه دفعات".split()
PEOPLE = "ابو ام جده جار جاره فهد ساره سعود زوجي زوجتي امي ابوي حماتي عيال راتب فاتوره سلفه قسط".split()
STAKES = "زعلان زعل خسر خسرت خساره ضاع ضاعت نسي نسيت نسيته محد ماحد ليش لا ما مو ولا بدون لكن بس غلط فخ انتبه وقف توقف خلص خلصت انتهى راح راحت اكل ياكل ياكله انخصم ينخصم ارتفع ارتفعت زادت غالي اغلى عليه دين سلفه متسلف متاخر طفت انقطع مصيبه صدمه ندم ممنوع قبل كذب سر".split()
YOU = "انت انتي انتم عندك عندكم بيتك بيتكم راتبك راتبكم فاتورتك فلوسك جيبك عليك عليكم لك لكم تدفع تدفعون تعرف وش كم مين ليش وين كيف".split()
OPENERS = [
    (r"^(السلام عليكم|اهلا|مرحبا|هلا|هاي|حياكم|ياهلا|صباح|مساء)", "تحية: محد فتح تيك توك عشان ينسلّم عليه"),
    (r"(في هذا الفيديو|في هالفيديو|بهالفيديو|اليوم (راح|بنتكلم|حابب|حبيت|بنوريك|ابي))", "مقدمة فيديو: احذفها وابدأ من النتيجة"),
    (r"^(تخيل|هل تعلم|هل سبق)", "فتحة إعلان محفوظة"),
    (r"^(تطبيق|حمل تطبيق|زاد |مع زاد)", "التطبيق قبل القصة: يبان إعلان من أول ثانية"),
]
ASKS = [r"اكتب\w* ", r"قول\w* ", r"علق\w* ", r"تابع\w* ", r"حمل(ه|وه|ها)? ", r"شارك\w* ", r"احفظ\w* ", r"ارسل\w* "]


def fold(text):
    """Same word, same letters: drop tashkeel and tatweel, join the alef and ta forms."""
    text = "".join(c for c in unicodedata.normalize("NFKC", text) if unicodedata.category(c) not in ("Mn", "Cf"))
    return text.replace("ـ", "").translate(FOLD).lower()


NUMBERS, PEOPLE, STAKES, YOU = ([fold(w) for w in x] for x in (NUMBERS, PEOPLE, STAKES, YOU))


def words(text):
    return re.findall(r"[^\W_]+", re.sub(r"(?<=\d)[,٬](?=\d)", "", fold(text)))


def has(word, lexicon):
    """Match with or without the attached و ف ب ل and ال."""
    forms = {word}
    for _ in range(2):
        forms |= {f[1:] for f in forms if len(f) > 3 and f[0] in "وفبل"}
        forms |= {f[2:] for f in forms if len(f) > 4 and f[:2] == "ال"}
    return bool(forms & set(lexicon))


def concrete(word):
    return word.isdigit() or has(word, NUMBERS) or has(word, PEOPLE)


def hook(line):
    w = words(line)
    n = len(w)
    payload = next((i for i, x in enumerate(w) if concrete(x) or has(x, STAKES)), None)
    c = sum(map(concrete, w))
    s = len({x for x in w if has(x, STAKES)})
    checks = {
        "الطول": 100 if 3 <= n <= 10 else max(0, 100 - (n - 10) * 12) if n else 0,
        "شيء محدد": min(100, 20 + 40 * c),
        "توتر": min(100, 25 + 45 * s),
        "البداية": 25 if payload is None else 100 if payload <= 2 else 65 if payload <= 5 else 35,
        "يخص المشاهد": 100 if any(has(x, YOU) for x in w) or re.search("[؟?]", line) else 50,
    }
    f = " ".join(w)
    flags = [why for pattern, why in OPENERS if re.search(pattern, f)]
    if TAG.search(line) or EMOJI.search(line):
        flags.append("هاشتاق أو إيموجي في الجملة الأولى")
    score = max(0, 0.6 * statistics.mean(checks.values()) + 0.4 * min(checks.values()) - 20 * len(flags))
    return round(score), min(checks, key=checks.get), flags


def beats(script, target, wpm):
    rows, t, notes = [], 0.0, []
    lines = [x.strip() for x in script.splitlines() if x.strip()]
    for line in lines:
        d = len(words(line)) / wpm * 60
        rows.append((t, d, line))
        t += d
    if rows and rows[0][1] > 3:
        notes.append(f"الجملة الأولى {rows[0][1]:.1f}ث، خلّيها أقل من 3")
    for i, (_, d, _l) in enumerate(rows[1:], 2):
        if d > 5:
            notes.append(f"سطر {i} طوله {d:.1f}ث: قسمه أو غيّر الصورة جواه")
    for i in range(len(lines) - 2):
        if not any(concrete(x) for line in lines[i:i + 3] for x in words(line)):
            notes.append(f"سطور {i + 1}-{i + 3}: لا رقم ولا اسم ولا شيء محدد")
            break
    if t > target:
        notes.append(f"أطول من الهدف بـ{t - target:.1f}ث: احذف حوالي {round((t - target) * wpm / 60)} كلمة")
    return rows, t, notes


def key(text):
    return " ".join(words(TAG.sub(" ", text or ""))[:7])


def caption(text, posts=()):
    out = []
    add = lambda level, msg: out.append((level, msg))
    size = len(text.encode("utf-16-le")) // 2
    tags = TAG.findall(text)
    first = next((x.strip() for x in text.splitlines() if x.strip()), "")
    f = fold(TAG.sub(" ", text)) + " "
    asks = sum(bool(re.search(r"(^|\s)[وف]?" + a, f)) for a in ASKS)
    add("PASS" if 0 < size <= 2200 else "FAIL", f"الطول {size}/2200")
    add("PASS" if len(tags) <= 5 else "FAIL", f"هاشتاقات {len(tags)}/5")
    add("PASS" if len(first) <= 90 else "WARN", f"السطر الأول {len(first)} حرف (حدّنا 90)")
    add("FAIL" if re.search(r"(^|\s)(زاد|تطبيق)(\s|$)", fold(first)) else "PASS", "القصة قبل التطبيق في السطر الأول")
    add("WARN" if "http" in text or "www." in text else "PASS", "بدون رابط (الكابشن ما ينضغط)")
    add("PASS" if asks <= 1 else "WARN", f"طلبات {asks}، واحد يكفي")
    add("PASS" if asks or re.search("[؟?]", text) else "WARN", "فيه سؤال أو طلب")
    if re.search(r"(الاول في|اول تطبيق|اول بيت رقمي|الاف العائلات|المفضل|بلا منافس|رقم واحد|الافضل)", f):
        add("FAIL", "ادعاء محتاج إثبات (الأول / المفضل / آلاف)")
    same = [p for p in posts if key(p.get("text")) and key(p.get("text")) == key(text)]
    if posts:
        add("FAIL" if same else "PASS", f"مكرر على الصفحة: {len(same)} مرة")
    return out


def load_posts(path):
    data = json.load(open(path, encoding="utf-8"))
    return data["items"] if isinstance(data, dict) else data


def rank(posts):
    rows = []
    for p in posts:
        m = {x["type"]: x["value"] for x in p.get("metrics") or []}
        if p.get("text") and "views" in m:  # stories have no caption and their own numbers
            rows.append({"text": re.sub(r"\s+", " ", p["text"]).strip(), "views": m["views"], "watch": m.get("averageTimeWatched"),
                         "shares": m.get("shares", 0), "comments": m.get("comments", 0), "at": (p.get("sentAt") or "")[:10]})
    median = statistics.median(r["views"] for r in rows) if rows else 0
    for r in rows:
        r["x"] = r["views"] / median if median else 0
    groups = {}
    for r in rows:
        groups.setdefault(key(r["text"]), []).append(r)
    return sorted(rows, key=lambda r: -r["x"]), median, [g for g in groups.values() if len(g) > 1]


def test():
    good, bad = hook("أبو فهد زعلان من جاره على 500 ريال!"), hook("أهلاً بكم، اليوم حابب أتكلم معكم عن الميزانية")
    assert good[0] >= 70 and not good[2], good
    assert bad[0] < 40 and bad[2], bad
    assert has(fold("والراتب"), PEOPLE) and words("٥٠٠ ريـالٍ") == ["500", "ريال"] and words("18,000") == ["18000"]
    assert all(concrete(w) for w in words("وفاتورة الراتب راتب والجار بسعرين")) and has(fold("أغلى"), STAKES)
    assert beats("كلمة " * 13, 30, 130)[1] == 6.0
    clean = "مين عليه لمين؟\nمن آخر واحد تسلّفت منه؟\n#سلفة"
    assert all(level == "PASS" for level, _ in caption(clean)), caption(clean)
    assert any(level == "FAIL" and "مكرر" in m for level, m in caption(clean, [{"text": clean}]))
    assert ("FAIL", "هاشتاقات 6/5") in caption("سؤال؟ " + "#ا " * 6)
    post = lambda text, views: {"text": text, "metrics": [{"type": "views", "value": views}]}
    rows, median, repeats = rank([post("أ ب", 10), post("أ ب", 20), post("ج د", 90), {"text": "", "metrics": []}])
    assert median == 20 and rows[0]["x"] == 4.5 and len(repeats) == 1
    assert rank([]) == ([], 0, [])
    print("OK")


def main(a):
    if a[:1] == ["test"]:
        return test()
    if len(a) < 2 or a[0] not in ("hook", "beats", "caption", "rank"):
        sys.exit(__doc__)
    opt = lambda name, default: a[a.index(name) + 1] if name in a else default
    if a[0] == "rank":
        rows, median, repeats = rank(load_posts(a[1]))
        print(f"{len(rows)} posts, median {median:g} views")
        for r in rows:
            print(f"{r['x']:5.1f}x {r['views']:6g}  watch {r['watch'] if r['watch'] is not None else '-':>6}  shares {r['shares']:g}  comments {r['comments']:g}  {r['at']}  {r['text'][:55]}")
        for g in repeats:
            print(f"REPEATED {len(g)}x: {g[0]['text'][:55]}  views {[round(r['views']) for r in g]}")
        return
    text = open(a[1], encoding="utf-8").read()
    if a[0] == "hook":
        for (score, weak, flags), line in sorted(((hook(x), x) for x in text.splitlines() if x.strip()), key=lambda r: -r[0][0]):
            print(f"{score:3}  {line}\n     الأضعف: {weak}" + "".join(f"\n     ✗ {f}" for f in flags))
    elif a[0] == "beats":
        rows, total, notes = beats(text, float(opt("--target", 35)), float(opt("--wpm", WPM)))
        for t, d, line in rows:
            print(f"{int(t // 60)}:{t % 60:04.1f}  {d:4.1f}s  {line}")
        print(f"total ~{total:.1f}s", *("- " + n for n in notes), sep="\n")
    else:
        checks = caption(text, load_posts(opt("--posts", "")) if "--posts" in a else ())
        for level, msg in checks:
            print(level, msg)
        sys.exit(any(level == "FAIL" for level, _ in checks))


if __name__ == "__main__":
    main(sys.argv[1:])
