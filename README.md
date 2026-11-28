# BowlIQ for iOS

**Film a delivery. Get your speed, your action, and a clip worth posting.**

A radar gun costs around £800 and lives at county grounds. BowlIQ measures how fast
you bowl from an ordinary phone video — on the phone, in a few seconds — then hands
you a card with your own release frame, your own skeleton and the number on it, ready
for the share sheet.

<p align="left">
  <img src="docs/home.png" width="215">
  <img src="docs/map.png" width="215">
  <img src="docs/results.png" width="215">
  <img src="docs/pose3d.png" width="215">
</p>

---

## Nets Mode

Prop the phone at the side of the net and bowl an over. It records one continuous take
and watches for each delivery as it happens — wrist above the head, then back down —
cuts that ball out of the recording, measures it, and starts looking for the next one.
Six balls, six clips, the fastest marked. Hands free from the first ball to the last.

While you bowl, the ball count, your last speed and the session's fastest go to the
Lock Screen, the Dynamic Island and your Apple Watch, so you can read them from your
mark without picking the phone up.

## The feed and the map

The app opens on a feed of deliveries. Each one is a post: who bowled it and when, the
club, the speed with the front knee angle and the release time beside it, then a strip
you push sideways — a map of where it was bowled, the clip itself, and the frame the
ball left the hand with the action drawn on it, bowling arm in gold and front leg in
red.

Behind it is a map of the country: 92 cricket clubs from Truro and Plymouth up through
Cardiff, Birmingham and Leeds to Grange CC in Edinburgh. Clubs with a delivery posted
glow gold and grow their speed as you zoom in. The rest are an invitation — nobody is
the first person to post from Spencer CC twice.

## The card that leaves

Share hands back a 1080 × 1920 card built to be read in about a second: the frame the
ball left the hand with the skeleton on it, one enormous number, your club, where that
number places you, and **"Can you beat 63 mph?"**

A number on its own is a brag. A number with a club under it and a question after it is
a challenge to everyone else at that club. A club cricketer has never seen their own
release frame with a number on it — and plenty of people will download the thing that
made the clip their mate posted.

<p align="left"><img src="docs/share-clip.png" width="260"></p>

## It runs on the phone

Every number comes from Apple's Vision framework and the Neural Engine, on the handset.
It works in flight mode, and no clip ever leaves the device.

- **Body pose per frame** across the whole clip, with a second zoomed pass when the
  bowler is small in shot.
- **3D body pose** at the moment of release — the one view a single camera can never
  give you, and the one a coach actually watches.
- **AVFoundation** recording and reading the same session at once, so Nets Mode can
  measure a delivery and keep the footage of it.
- **ActivityKit** for the Live Activity, **WatchConnectivity** for the watch.
- **AVAssetWriter** to burn the telestration into a new vertical clip, frame by frame.

## How the measurement works

**The bowler is the ruler.** No radar, no LiDAR, no calibration card. The app knows
your height, finds it in the frame, and everything else is arithmetic — measured per
frame, because a bowler running in from the boundary changes size many times over
across one clip.

**Pace comes from two routes and the better one wins.** The hand's own frame-to-frame
speed is the direct measurement; arm speed times arm length (*v = ωr*) comes at it from
the whole limb, which stays readable through the blur of a fast arm. The app takes
whichever route reads higher.

**Release and foot contact come from the landmarks.** The bowling arm is the one whose
wrist moves fastest while high above its own shoulder — a shape nothing else in the
game makes.

## Running it

```bash
brew install xcodegen      # the Xcode project is generated from project.yml
xcodegen generate
open BowlIQ.xcodeproj
```

Xcode 16+, iOS 18. A device for live capture; the Simulator for everything else.

Launch arguments for demos and screenshots: `-tab discover|map|history|profile`,
`-film`, `-nets`, `-watch`, `-story`, `-sample nets|hatfield|parry`.

`Tools/ingest.sh <video> <name> [left|right]` builds this app's own model code into a
macOS binary and runs the same pipeline from the command line, printing the release
time and the speed and writing the landmark archive the app bundles.
