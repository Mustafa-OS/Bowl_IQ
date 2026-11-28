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

## The feed

The app opens on a feed of deliveries. Each post is one ball: the bowler, their club,
the speed with the front knee angle and release time beside it, then a strip you push
sideways — a map of where it was bowled, the clip, and the release frame with the
action drawn on it, bowling arm in gold and front leg in red. Story rings along the
top show who bowled most recently. Double tap to like.

Behind it is a map of 92 clubs, Truro to Edinburgh. Clubs with a delivery glow gold
and grow their speed as you zoom in. The rest are an invitation — nobody is the first
person to post from Spencer CC twice.

## The card that travels

Share hands back a 1080 × 1920 card: the release frame with the skeleton on it, one
enormous number, your club, your place in the field, and **"Can you beat 63 mph?"**

A number on its own is a brag. A number with a club under it and a question after it
is a challenge to everyone else at that club. Nobody downloads an analysis tool;
plenty of people download the thing that made the clip their mate posted.

<p align="left"><img src="docs/share-clip.png" width="260"></p>

## Nets Mode

Prop the phone at the net and bowl an over. It records one continuous take, spots each
delivery as it happens — wrist above the head, then back down — cuts that ball out,
measures it, and watches for the next. Six balls, six clips, fastest marked, hands
free throughout. Your ball count, last speed and session best go to the Lock Screen,
the Dynamic Island and your Apple Watch, so you can read them from your mark.

## On the phone

Every number comes from Vision and the Neural Engine, on the handset. It works in
flight mode, and no clip leaves the device.

**Vision body pose** per frame, with a zoomed second pass when the bowler is small in
shot · **3D body pose** at release, the view a single camera can never give you ·
**AVFoundation** recording and reading one session at once · **ActivityKit** and
**WatchConnectivity** · **AVAssetWriter** to burn the telestration into a vertical clip.

**The bowler is the ruler** — the app knows your height, finds it in the frame per
frame, and everything else is arithmetic. Pace comes from two routes and the better
wins: the hand's frame-to-frame speed, and arm speed times arm length (*v = ωr*),
which reads the whole limb and stays clear through a fast arm.

## Running it

```bash
brew install xcodegen      # the Xcode project is generated from project.yml
xcodegen generate && open BowlIQ.xcodeproj
```

Xcode 16+, iOS 18. Launch arguments: `-tab discover|map|history|profile`, `-film`,
`-nets`, `-watch`, `-story`, `-sample nets|hatfield|parry`. `Tools/ingest.sh` runs the
same pipeline from the command line.
