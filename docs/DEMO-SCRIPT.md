# BowlIQ — the 60 seconds

Four beats, because that is what the brief asks for: what it is, it working, the
clever bit, why it spreads. 152 words of voiceover, which is a comfortable minute
at a natural pace. Don't rush it — the pauses are where the screen does the work.

---

## 0:00–0:09 · What it is

**Screen** — cold open on the share card (`story.png`): the bowler at release,
the skeleton on him, **63 mph** underneath. Hold it for two seconds with no
narration, then cut to the app opening on Discover.

> "BowlIQ is a speed gun for cricket that's just your phone. Prop it up at the
> nets, bowl your over, and every ball comes back measured."

*(24 words)*

---

## 0:09–0:40 · Show it working

The longest beat, and the one the judges actually watch. One continuous take if
you can — no cuts inside it except where marked.

| Time | On screen | Say |
|---|---|---|
| 0:09 | Discover scrolls — posts, clubs, dates, faces | "A hundred deliveries, ninety-two clubs." |
| 0:13 | Tap the ball → **Nets Mode** row, pause on it | "You prop the phone at the nets and bowl. It spots each delivery on its own — wrist above the head, then back down — and cuts that ball out of one long recording." |
| 0:22 | **Try a sample → Outdoor net**. Results lands, hero number counts up | "Then it measures the hand at the moment the ball leaves it." |
| 0:28 | Scrub to the red release ring, drop to ¼× | "That red ring is the frame the ball goes. The yellow trail is the path of the hand." |
| 0:33 | Back to Discover, tap **Action** on a post | "Tap Action and it draws the bowler on that frame — bowling arm gold, front leg red — with the knee angle that turns a run-up into pace." |

*(66 words)*

**If you can film a real ball on a real phone, do that instead of the sample** —
it is the single biggest upgrade available. See "Running it on a phone" below.

---

## 0:40–0:50 · The clever bit

**Screen** — cut between three shots, about three seconds each: the skeleton
drawn live over the video; the Lock Screen with the Live Activity (ball count,
last speed, fastest); the watch screen with the big gold number.

> "All of it is Vision's body pose, on the phone. Nothing uploads, and it works
> in flight mode. Your ball count and last speed go to a Live Activity and to
> your watch — so you can read them from your mark."

*(43 words — this beat is the densest, so keep the pictures simple.)*

---

## 0:50–1:00 · Why it spreads

**Screen** — Share on a post → the story card builds → cut to the Map, England
filling with gold dots, then push in on London.

> "Every ball becomes a card: your speed, your skeleton, your club, and 'can you
> beat it?'. Your mate bowls one, and their club lights up on the map next to
> yours."

Last frame: the map, held, with the wordmark.

*(19 words)*

---

## What this is hitting

**Design.** Black page, one accent, cricket's own colours. The ball on the tab
bar is drawn — a radial falloff, a specular highlight, bounce light along the
shaded limb and a seam that narrows as it turns away. Don't say any of that;
just let it be on screen and sharp.

**Original.** Nobody has made this. A radar gun is eight hundred pounds and
lives at county grounds; this is the phone already in the bag. Say "speed gun"
in the first sentence and the originality lands on its own.

**Growth.** The loop is the last ten seconds and it is a real one: a measured
delivery produces a shareable card with a challenge on it, the challenge needs
the app to answer, and answering it puts a new club on a map that the answerer's
own team-mates then want to be on. Club against club is the engine, not
individual vanity.

---

## Capture notes

Record the simulator — it is crisp, deterministic and has no notification
risk:

```bash
xcrun simctl io booted recordVideo --codec h264 ~/Desktop/bowliq-raw.mov
```

Stop with ctrl-C. Then:

- Launch to a known screen with `xcrun simctl launch booted uk.bowliq.ios -tab discover`
  (also `-tab map`, `-film`, `-nets`, `-watch`).
- The feed is built from a fixed seed, so every take is identical. You can
  reshoot a beat and cut it against the others.
- Turn off the simulator's keyboard and leave the status bar alone; it reads as
  a real phone at this size.

**Edit.** Cut on the app's own motion — the number counting up, the cards
arriving, the heart bursting. No stock whoosh. No music with a drop in it. If
you want sound, something flat and quiet under the voice.

**The one thing to avoid:** narrating the UI. Nobody needs "and here I tap on
the Discover tab". Say what it does, let the screen show where you tapped.

---

## Running it on a phone

Worth ten minutes if you have them, because the brief says "on a real phone" and
because Nets Mode genuinely cannot run in the simulator — Vision's body pose is
absent there.

1. Open `BowlIQ.xcodeproj`, select the **BowlIQ** target → Signing & Capabilities.
2. Add your Apple ID under Team (a free one works) and pick your Personal Team.
3. Do the same for **BowlIQWidget** and **BowlIQWatch**, or remove the watch
   target from the scheme if it fights you — the phone app is what you're filming.
4. Plug the phone in, pick it as the destination, run. Trust the developer
   certificate in Settings → General → VPN & Device Management.

A free personal team gives a build that works for seven days. That is enough for
today and not enough to send to anyone, which is the next section.
