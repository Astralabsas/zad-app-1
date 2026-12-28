---
name: zad-social
description: Run Zad's TikTok and Instagram - plan, make, schedule and learn from videos, including the «حكاية بيت» series (30 episodes) and Zado family shorts. Use for "نزّل الحلقة", captions, hooks, posting through Buffer, reading views and watch time, competitor or trend research, weekly report, or turning viewers into app installs. Not for drawing the scenes themselves (zado-world, motion-film-3d).
---

# Zad on TikTok and Instagram

Goal, in order: people watch to the end → they follow → they install Zad. Audience: families in Saudi Arabia and the Gulf. On-screen words and voice are Saudi dialect; talk to the owner in Egyptian Arabic, short.

## Never
- Go beyond the owner's standing permission (2026-12-28): new, checked videos may be scheduled and published on both Zad pages without asking each time, with the TikTok promotional label and the AI label on. Give the owner each video's link when it is scheduled, so they can stop it. Deleting posts, paid ads and answering comments or messages still need a yes each time.
- Ask for, accept or write down a password or key. Connecting is done by the owner in Buffer and in Claude's connector settings.
- Promise a trend or a number of views. Never buy views, use engagement pods, fake comments or fake reviews.
- Invent a statistic, a price or an app feature. Every number on screen has its source. Every feature shown was tried in the real app.
- Say Zad diagnoses or changes a dose, tracks people without consent, or is "the first" or "without a rival".
- Copy a competitor's video, voice, character or music. Take the structure, not the work.
- Reply to comments or messages on the owner's behalf without showing the reply first.

## Helper skills
`tiktok-agent` (Arabic tools for openings, timing, captions and audits; use its `tt.py` for both pages) and the thirteen `ig-*` skills for Instagram formats: carousel, story, profile, plan. This file wins where they differ: we publish through Buffer under the standing permission above. `ig-*` is installed per machine; if missing, clone https://github.com/Jakeschincariol/instagram-agent-skill and copy `skills/ig-*` to `~/.claude/skills/`.

## The weekly round
1. **Read** last week's numbers (below). One sentence each: what held people, what lost them.
2. **Choose** next videos from the series list or a fresh idea. One idea per video.
3. **Write** three openings for each, pick one, say why.
4. **Make** it with `short-form-video` (rhythm, safe areas) plus `zado-world` or `motion-film-3d` for pictures.
5. **Check** with the list below, then schedule it and send the owner the video link, captions and time.
6. **Schedule** on the days in `promo-shorts/social/PLAN.md`. Read the post back and confirm channel, time and video.
7. **Record** the result in `promo-shorts/social/LOG.md`.

## The series «حكاية بيت»
The 30 stories are in `promo-shorts/salary/SERIES.md` on branch `promo/who-eats-salary`. Episodes 1 to 3 are in `salary/final/` there; episode 4 is `veo/ep4/hekayat-bayt-04.mp4` on `promo/ep4-voice`. Episode 5 is «السلفة المنسية». Ask the owner which ones are already published.

Views were low on the first episodes. What their opening frames show, still a guess until the numbers are read:

| Seen in episodes 1 to 3 | From episode 5 |
|---|---|
| Logo and series name from the first frame, looks like an advert | No logo until the end |
| The question arrives at second 5 or 6 | The question or the odd thing is in the first second, spoken and written |
| A title card held about 2 seconds (1 and 2) | No title card; a small label at most |
| 78 to 93 seconds | About 30 seconds until people stay, then test longer |
| Many beats: islands, digital home, slogan, teaser | Hook → one problem → one turn → one answer from the app |
| Generated photo-like people | Test against Zado's family |

**Test first:** episode 5 in two versions, Abu Fahd and Zado's family. Same story, length, hour and caption, on different days. Change one thing at a time. Two videos are a hint, not proof: repeat the winner's form on the next two before deciding for the season.

## Opening
Something already happening, a number that hurts, or a line people say at home. No greeting, no "in this video", no brand. It must work with the sound off. The last line sends people to the comments with a question they can answer from their own home.

## Caption
- First line: the question, not the app. Then one line on Zad. TikTok with video: 2,200 characters at most; Instagram: 2,200. Use far fewer.
- 3 to 5 tags: the subject, the audience, the series. No long lists of general ones.
- One request only: comment, follow or install. The narrator asks for an install in at most one video in three; a small "زاد على Google Play" card at the end is fine in all.
- The website says Google Play is live and App Store is coming. Check before every install request, and never send iPhone owners to something they cannot download.
- TikTok requires the "Your brand" disclosure on videos that promote Zad (`metadata.tiktok.isBrandOrganic: true`); without it a video can lose the For You feed. Tell the owner the label shows.
- Realistic generated people or scenes need the platform's AI label. Tell the owner it is needed and confirm it is on before publishing.

## Publishing with Buffer (Free plan)
Free holds 3 channels and 10 scheduled posts per channel at a time, and 30 days of numbers. Use the `buffer` CLI (signed in by the owner on 2026-12-28; read `buffer context` first). Before any write, run `buffer channels list` and confirm each page really is a Zad page, then `--dry-run`. Never post the same video twice on one page. Instagram must be a professional account; TikTok a business account.

1. First time: `get_account`, `list_channels`, then one **draft** as a trial. Never test with a public post.
2. Upload: MP4, up to 1 GB, 1080x1920. Set the cover with `thumbnailOffset`.
3. Instagram type is `reel`. TikTok takes one video. One post per channel, caption fitted to each.
4. Send times with their offset (Riyadh is `+03:00`). Say the time to the owner in Saudi and Egyptian time.
5. `automatic` posts by itself. Use `notification` when a trending sound must be added by hand from the phone. A business TikTok account may be limited to the commercial sound library.
6. After the time passes, read the post: `sent`, or `error` with its reason. Report errors, never retry blindly: it can publish twice.

If Buffer is not connected, hand over the file link, caption, tags and time so the owner can post by hand.

## Reading the numbers
`list_posts` or `get_post` with `includeMetrics: true`. Numbers appear up to 24 hours after posting and refresh daily, for 30 days. Judge a video after 48 hours at the earliest.

| Look at | It tells you | If weak |
|---|---|---|
| Average watch time ÷ length | whether they stayed | shorten, move the turn earlier |
| Drop in the first 3 seconds (owner's screenshot) | the opening | new first second, same story |
| Shares and saves | worth passing on | make it more useful or more like their home |
| Comments | whether it touched them | better closing question |
| Views | how far it was shown | read last, it follows the others |
| Installs that day (Play Console) | the real goal | clearer reason to install |

Compare with our own median, not with famous accounts. A `0` may mean the platform did not report it. With fewer than about 5 videos of one kind, say "early sign", never "proven".

## Competitors and trends
Search public pages first. `ScrapeAtlas/social-media-agent-skills` (MIT) can find posts that beat an account's own average and collect openings, but its data runs on credits: inspect the files before installing, use the free credits only, never add a card. Report: link, why it worked, what we would do our own way. Follow a trend only if the story still makes sense without it.

## Check before scheduling
- First second understood with no sound?
- Words inside the middle 900x1400, 4 to 7 per line, spelling read twice?
- Every feature real, every number sourced?
- Voice clear above the music, music allowed for commercial use?
- Loops or ends on a question?
- Would you send it to your own family?

## Weekly report to the owner
Five lines: best video and why, weakest and why, one thing we stop, one thing we repeat, what I need from you.
