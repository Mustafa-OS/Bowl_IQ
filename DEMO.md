# The 60 seconds

One minute, live, on the phone. Open the app before you start and leave it on the
home screen — the figure turning there is a real release read off the clip you're
about to run, and it's doing work while you talk.

---

**0:00 — the problem** *(home screen, don't touch it yet)*

> "A radar gun costs about eight hundred quid and lives at county grounds. I've
> played cricket my whole life and I have no idea how fast I bowl. Nor does anyone
> I play with."

**0:08 — run it** *(tap "In the nets")*

> "That's a clip off my phone. Everything from here happens on the handset — Vision,
> the Neural Engine, no server. I'm in flight mode."

**0:16 — the number** *(results screen lands)*

> "Hand speed at release. The skeleton is locked to the video clock, the red ring is
> the frame the ball leaves, and the yellow trail is the path of the hand."

*Scrub it. Drop to ¼×.*

**0:26 — how it knows** *(this is the bit that sells it)*

> "There's no radar and no calibration card. **The bowler is the ruler** — it knows
> my height, finds it in the frame, and everything else is arithmetic. And it
> measures that height every single frame, because a bowler running in from the
> boundary changes size twelve-fold across one clip."

**0:36 — the 3D** *(scroll down, drag the figure)*

> "A single camera can't show how far the shoulders have come round, and that's most
> of what a coach actually watches. So it reads the release in 3D off one ordinary
> frame and lets you walk round it."

*Tap "From behind".*

**0:46 — the loop** *(tap share, let it render)*

> "And this is the point. Nobody downloads an analysis tool. But a club cricketer has
> never seen their own release frame with a number on it — so it gives you a vertical
> clip, slowed down, numbers burned in, straight to TikTok. Your mates see it. They
> want theirs."

*Share sheet opens.*

**0:56 — the honest close**

> "It's an indication, not a radar gun, and it says so on every screen. 25 fps footage
> can't support better. That's in the README, along with the three bugs that nearly
> ruined it."

---

## If they push

**"How accurate is it?"**
Ball-park, deliberately. Two independent routes to the number and it takes the larger,
because a missed frame can only ever make it read low. 60 fps footage is noticeably
steadier than 25. I'd rather say that than print a confident wrong number — which is
why anything it can't measure says why instead.

**"Why not just track the ball?"**
Tried it. Vision's trajectory detection needs a stationary camera and found nothing in
any of the handheld match clips — zero detections across three, even wide open. Ruled
out with evidence rather than assumed.

**"Does this work for anything but cricket?"**
The pipeline is sport-agnostic — pose, phases, scale from the athlete's height. Cricket
is where I know the metrics well enough to be honest about them, and a narrow scope
that's right beats a broad one that's vague.

**"What's the growth loop?"**
The export is the loop. The clip carries the wordmark and "How fast do you bowl?" An
obvious next step is a shareable challenge — a number to beat, which is how every
club WhatsApp group already works.

## Props

- **Flight mode on.** It genuinely all runs on the phone and it's worth proving.
- Brightness up. It's a dark interface.
- Know your own numbers for the lead sample cold: 102 km/h, 175° front knee.

## If something breaks

The three samples ship with their landmarks precomputed, so they open instantly and
can't fail on the day. If the share render stalls, the still-image fallback still
produces a card. If the whole results screen misbehaves, the home screen's turning
figure is itself real output.
