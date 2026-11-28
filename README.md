# BowlIQ for iOS

**Film a delivery. Get your speed, your action, and a clip worth posting.**

A radar gun costs around £800 and lives at county grounds. Nearly every cricketer in
the country has no idea how fast they bowl. This measures it from an ordinary phone
video, on the phone, in a few seconds — then hands you a vertical clip with your own
release frame, your own skeleton and the number burned into it, ready for the share
sheet.

<p align="left">
  <img src="docs/map.png" width="215">
  <img src="docs/club.png" width="215">
  <img src="docs/results.png" width="215">
  <img src="docs/pose3d.png" width="215">
</p>

---

## Why it has to be an app

Not a wrapper round a website. Every number here comes from Apple's Vision framework
and the Neural Engine, running on the handset:

- **Body pose per frame** across the whole clip, with a second zoomed pass when the
  bowler is small in shot.
- **3D body pose** at the moment of release — the one view a single camera can never
  give you.
- **Nets Mode**: one continuous recording, Vision on every second frame, each delivery
  spotted as it happens and cut out of the take on its own.
- **A Live Activity** carrying the ball count, the last speed and the fastest of the
  session to the Lock Screen and the Dynamic Island, and **WatchConnectivity** putting
  the same three numbers on your wrist — the only two screens you can read from your
  mark.
- **AVAssetWriter** to burn the telestration into a new vertical clip frame by frame.
- **The share sheet**, straight into TikTok, Instagram or a WhatsApp group.

It works in flight mode. Nothing is uploaded, and a postcode-sized clip never leaves
the phone.

## The loop

**The app opens on a feed of deliveries.** Each one is a post: who bowled it and when,
the club, the speed with the front knee angle and the release time beside it, then a
strip you push sideways — a map of where it was bowled, the clip itself, and the frame
the ball left the hand with the action drawn on it.

**Behind it is a map of the country.** 92 cricket clubs, from Truro and Plymouth up
through Cardiff, Birmingham and Leeds to Grange CC in Edinburgh. The ones with a
delivery posted glow gold and grow their speed as you zoom in; the rest sit quiet, and
that is the pitch as much as the ones that don't. An empty club is an invitation —
nobody is the first person to post from Spencer CC twice.

Share hands back a 1080 x 1920 card built to be read in about a second: the frame the
ball left the hand with the skeleton on it, one enormous number, your club, where that
number places you, and **"Can you beat 63 mph?"** A number on its own is a brag. A
number with a club under it and a question after it is a challenge to everyone else at
that club. Share also runs the real pipeline over the video itself, for a vertical
clip with the telestration burned in.

A club cricketer has never seen their own release frame with a number on it. Nobody
downloads an analysis tool; plenty of people download the thing that made the clip
their mate posted.

<p align="left"><img src="docs/share-clip.png" width="260"></p>

## How the measurement works

**The bowler is the ruler.** There is no radar, no LiDAR and no calibration card. The
app knows your height, finds it in the frame, and everything else is arithmetic. That
apparent height is measured *per frame*, because a bowler running in from the boundary
can change size twelve-fold across one clip — one height for the whole clip makes the
run-up look slow and release wrong by whatever factor the bowler happened to grow by.

**Pace comes from two routes, and the larger wins.** The hand's own frame-to-frame
speed is the direct measurement, but it reads low: at 25–30 fps the hand crosses most
of a body height between frames and the pose model loses it in exactly the frames
where it is fastest. Arm speed times arm length (*v = ωr*) survives that, because the
*direction* of the arm is a whole-limb property rather than a four-pixel one. A missed
frame can only make this read low, so the app takes whichever route gives more.

**It is an indication, not a radar gun,** and it says so on every screen it appears on.

**Release, front-foot contact and back-foot contact** are found from the landmarks:
the bowling arm is the one whose wrist moves fastest while high above its own shoulder,
which is a shape nothing else in the game makes.

**Anything that cannot be measured says so, and says why** — "the arm couldn't be
followed through release in this clip" rather than a confident wrong number.

## Three bugs worth knowing about

These were real, and each one is the kind that looks like a maths error and isn't:

1. **Picking the largest person each frame** flips between the bowler, the batter and
   the umpire. A body that jumps across the frame between two frames reads downstream
   as a hand travelling at 300 km/h. The subject is now tracked: after the first
   sighting it is whoever is closest to where the subject was.
2. **Phone video is stored landscape with a rotation attached**, so the raw buffer has
   the bowler lying on their side. Vision gets the track's orientation; the exporter
   uses the same orientation enum rather than the transform matrix, because Core
   Image's y-up space and the matrix's y-down convention disagree and applying it
   directly turns the clip upside down.
3. **Modern iPhone video is 10-bit HLG in BT.2020** and decodes blown to white. The
   decoder is asked to tone-map to Rec. 709 on the way out. This is the common case for
   user footage, not an edge case.

## Honest limits

- Speed is a ball-park. 25–30 fps footage cannot support better; 60 fps and up is
  noticeably steadier, which is why the lead sample is a 60 fps phone clip.
- It measures the **hand**, not the ball. The ball is not tracked — Vision's trajectory
  detection needs a stationary camera and finds nothing in handheld match footage, which
  was tested and ruled out rather than assumed.
- A bowler who is a fifth of the frame high is at the edge of what the pose model can
  read. The zoomed pass helps; it does not work miracles.
- **Vision's body pose does not run in the iOS Simulator at all.** The bundled samples
  ship with their landmarks precomputed so the app stays reviewable there, and so they
  open instantly. Anything the user films or picks is read live on the device.
- It describes movement. It does not diagnose injury, and never will.

## Running it

```bash
brew install xcodegen      # the project file is generated, not committed
xcodegen generate
open BowlIQ.xcodeproj
```

Needs Xcode 16+ and iOS 18. A real device for live capture and for analysing your own
clips; the Simulator for everything else.

Launch arguments, for demos and screenshots: `-tab discover|map|history|profile`,
`-film`, `-nets`, `-watch`, `-story`, `-sample nets|hatfield|parry`, `-export`,
`-club <id>`, `-share`.

`Tools/ingest.sh <video> <name> [left|right]` builds this app's own model code into a
macOS binary and runs the same pipeline on a clip from the command line. It prints the
release time and the speed and writes the landmark archive the app bundles — which is
how the sample clips got their numbers, and how they can be checked.

## Where the thinking came from

The metric definitions, the phase detection and the "say why it's missing" discipline
started life in a BowlIQ web prototype. This app is the part that had to be native:
Vision, the Neural Engine, ActivityKit and the camera are not things a browser can
reach, and a 40 MB clip is not something anyone should have to upload to find out how
fast they bowl.
