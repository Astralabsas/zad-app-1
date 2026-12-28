---
name: tiktok-agent
description: Run a TikTok account in Arabic - write and score openings, time scripts, lint captions, find what beats a page's own normal, audit past videos, plan the week, draft comments and replies, fix the profile. Use for any TikTok job ("هوك", "سكريبت تيك توك", "كابشن", "ليه الفيديو مات", "خطة الأسبوع", "رد على التعليقات", "حلل الصفحة"). The TikTok partner of the ig-* skills. For Zad's own rules, approval and publishing, zad-social decides.
---

# TikTok agent

The same jobs as the thirteen `ig-*` skills, for TikTok and for Arabic. The structure follows [instagram-agent-skill](https://github.com/Jakeschincariol/instagram-agent-skill) (MIT, Jake Schincariol); text and code here are our own.

Read `voice.md` in this folder first: who is speaking, to whom, and what may not be claimed.

```bash
python3 tt.py hook  hooks.txt                      # rank openings, one per line
python3 tt.py beats script.txt --target 35         # time it, one shot per line
python3 tt.py caption caption.txt --posts posts.json   # lint, and catch a repeat
python3 tt.py rank  posts.json                     # each post against the page's median
```

`posts.json` comes from Buffer (needs the organisation and channel ids from `buffer channels list`):

```bash
buffer posts list --limit 100 --json '{"organizationId":"ORG","filter":{"channelIds":["CHANNEL"],"status":["sent"]}}' \
  --fields 'items.{id,text,sentAt,externalLink,metrics.{type,value},metricsUpdatedAt},pageInfo' --output json > posts.json
```

Keep it out of the repo: the repo is public. The `ig-*` hook and timing scripts read only Latin letters, so use `tt.py` for Arabic on Instagram too.

## Pick the job

**Video.** Three openings of different kinds (a loss with a number, a question from home, a scene already happening), then `hook`. Throw out the flagged ones and choose by judgement: the score only catches weak lines, it does not predict views. Write one shot per line and run `beats`. Shape: 0-3 s the odd thing, by 7 s why it concerns them, one idea per shot, the turn, one answer, one question that brings them back to the first line.

**Research.** 6 to 12 pages of similar size. For each video note page, that page's median, views, opening words, length and closing request. Only 3x a page's own median or more is a signal. The owner opens TikTok and sends links or screenshots; no crawler, no login, no paid scraper. Take the structure, never the video.

**Caption.** First line is the story or question, never the app. One request. Up to 5 tags. Say the words people search in a normal sentence. `caption` must have no FAIL.

**Audit.** `rank`, then read watch time ÷ length before views. Views with no watch time means the opening or the wrong audience; watch time with no views means it was shown to few people. Repeated captions are listed at the bottom. Under 5 videos of a kind is an early sign, not proof.

**Plan.** 3 or 4 new videos a week, no reposts. One from the news or season, one from what people search, one series episode. For each: the opening line, the source of any number, the day.

**Comments on our videos.** Sort into: a home problem like the video's (answer fully), a question many share (make it the next video and reply with it), disagreement (grant the true part, once), praise (a few words), abuse (nothing). TikTok comment text may not reach Buffer; ask for a screenshot.

**Comments on other pages.** Something from experience or a real question, one or two sentences. No pitch, no link, no emoji-only.

**Profile.** One line: who it is for and what changes at home. One link. Three pinned videos: best watched, what the app does, first episode. Covers with four words at most.

**Reuse.** One episode gives the statistic alone, the turn alone, and the question alone. Each must stand by itself with a new opening and a new caption.

## Rules TikTok sets
Checked 2026-12-28. Check again if older than two months.

- **Promoting our own business must be disclosed**: "you must turn on the Commercial Content Disclosure setting". For our own product the choice is "Your brand", shown as "Promotional content". If it is missing, the video "may not be eligible for distribution in the For You feed". In Buffer: `metadata.tiktok.isBrandOrganic: true`. [Advertisers](https://ads.tiktok.com/help/article/about-the-commercial-content-disclosure-setting-for-advertisers), [developer guidelines](https://developers.tiktok.com/doc/content-sharing-guidelines).
- **AI label** for realistic generated people or scenes: `isAiGenerated: true`.
- Caption through the API: 2,200 characters ([reference](https://developers.tiktok.com/doc/content-posting-api-reference-direct-post)). Five tags is reported by the press, not found in TikTok's own pages.
- Music: use only tracks cleared for commercial use.

## Never
- Publish, schedule, edit, delete, comment, reply or message without a yes for that exact thing. A standing permission recorded in `zad-social` counts as that yes, for what it names only.
- Automate comments, follows, likes or messages.
- Invent a number, a review, a customer or a feature.
- Hide that a video is AI-made or promotional.
