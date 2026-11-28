# BowlIQ for iOS

**The social network for cricketers, built on a number nobody could get before.**

Strava has your run. Every cricketer in the country bowls, and none of them knows how
fast. BowlIQ measures it from an ordinary phone video — on the phone, in seconds — and
turns every delivery into something worth posting.

<p align="left">
  <img src="docs/home.png" width="215">
  <img src="docs/map.png" width="215">
  <img src="docs/results.png" width="215">
  <img src="docs/pose3d.png" width="215">
</p>

---

## A feed of deliveries

The app opens on a feed. Each post is one ball: who bowled it and when, their club,
the speed with the front knee angle and release time beside it, then a strip you push
sideways — a map of where it was bowled, the clip, and the frame the ball left the
hand with the action drawn on it, bowling arm in gold and front leg in red.

A story ring along the top shows who has bowled most recently. Double tap a clip to
like it. Tap a face to watch their ball.

## A map of the country

92 cricket clubs, from Truro and Plymouth up through Cardiff, Birmingham and Leeds to
Grange CC in Edinburgh. Clubs with a delivery posted glow gold and grow their speed as
you zoom in. The rest are an invitation — nobody is the first person to post from
Spencer CC twice.

Club against club is the engine. Your mate bowls one, their club lights up next to
yours, and their team-mates want to be on it too.

## The card that travels

Share hands back a 1080 × 1920 card, readable in about a second: the release frame
with the skeleton on it, one enormous number, your club, your place in the field, and
**"Can you beat 63 mph?"**

A number on its own is a brag. A number with a club under it and a question after it
is a challenge to everyone else at that club. Nobody downloads an analysis tool;
plenty of people download the thing that made the clip their mate posted.

<p align="left"><img src="docs/share-clip.png" width="260"></p>

## Nets Mode

Prop the phone at the side of the net and bowl an over. It records one continuous take
and spots each delivery as it happens — wrist above the head, then back down — cuts
that ball out, measures it, and watches for the next. Six balls, six clips, fastest
marked, hands free throughout.

While you bowl, the ball count, your last speed and the session's fastest go to the
Lock Screen, the Dynamic Island and your Apple Watch, so you can read them from your
mark.

## It runs on the phone

Every number comes from Apple's Vision framework and the Neural Engine, on the
handset. It works in flight mode, and no clip leaves the device.

**Vision body pose** per frame, with a second zoomed pass when the bowler is small in
shot · **3D body pose** at release, the view a single camera can never give you ·
**AVFoundation** recording and reading one session at once · **ActivityKit** and
**WatchConnectivity** for the Lock Screen and the wrist · **AVAssetWriter** to burn
the telestration into a vertical clip.

## How it measures

**The bowler is the ruler.** The app knows your height, finds it in the frame, and
everything else is arithmetic — measured per frame, because a bowler running in from
the boundary changes size many times over across one clip.

**Pace comes from two routes and the better one wins:** the hand's own frame-to-frame
speed, and arm speed times arm length (*v = ωr*), which reads the whole limb and stays
clear through a fast arm.

**Release and foot contact come from the landmarks.** The bowling arm is the one whose
wrist moves fastest while high above its own shoulder — a shape nothing else in the
game makes.

## Running it

```bash
brew install xcodegen      # the Xcode project is generated from project.yml
xcodegen generate && open BowlIQ.xcodeproj
```

Xcode 16+, iOS 18. A device for live capture; the Simulator for everything else.
Launch arguments: `-tab discover|map|history|profile`, `-film`, `-nets`, `-watch`,
`-story`, `-sample nets|hatfield|parry`.

`Tools/ingest.sh <video> <name> [left|right]` runs the same pipeline from the command
line, printing the release time and speed and writing the landmark archive the app
bundles.
