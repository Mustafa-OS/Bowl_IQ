# BowlIQ

An iPhone app that measures how fast you bowl from an ordinary phone video, on the phone, in a few seconds. Every delivery becomes a post with your speed, your action drawn over the release frame, and your club.

Swift · SwiftUI · Vision · ActivityKit · WatchKit · AVFoundation

[![BowlIQ demo video](docs/demo.jpg)](https://github.com/Mustafa-OS/Bowl_IQ/releases/download/media/BowlIQ-demo.mp4)

**[Watch the 60-second demo](https://github.com/Mustafa-OS/Bowl_IQ/releases/download/media/BowlIQ-demo.mp4)**

<p>
  <img src="docs/home.png" width="200">
  <img src="docs/map.png" width="200">
  <img src="docs/results.png" width="200">
  <img src="docs/pose3d.png" width="200">
</p>

## What it does

- Film a ball and get the speed, the front knee angle and the release time.
- A feed of deliveries from other bowlers, and a map of clubs that shows the fastest ball at each.
- A share card for each ball that asks "Can you beat 63 mph?" with your club underneath.
- Nets mode: prop the phone up, bowl an over in one take, and it cuts out each ball. Your ball count and speed show on the Lock Screen, the Dynamic Island and your Apple Watch.

## How it works

Everything runs on the phone, so it works in flight mode and no video leaves the device.

- Vision finds the bowler's body in each frame, with a zoomed second pass when they're small in shot.
- The bowler's own height sets the scale, so the app needs no markers on the pitch.
- Speed comes two ways and it keeps the better one: how far the hand moves between frames, and arm speed times arm length (v = ωr).
- A 3D body pose at release (`VNDetectHumanBodyPose3DRequest`) gives the action from an angle the camera didn't see.

## Limits

The speed is how fast your bowling hand is moving as the ball leaves it, so it's an estimate, not a radar reading. At 30 frames a second it's rough, and 60 is noticeably steadier. The feed, the profiles and the club map use sample data, because there's no server yet.

## Run it

```bash
brew install xcodegen
xcodegen generate && open BowlIQ.xcodeproj
```

Needs Xcode 16 or later and iOS 18. `Tools/ingest.sh` runs the same analysis on a video from the command line.

---

<sub>Built by <b>Mustafa Suleman</b>, MEng Design Engineering, Imperial College London · <a href="https://github.com/Mustafa-OS">More projects</a> · <a href="https://www.linkedin.com/in/mustafaosuleman/">LinkedIn</a></sub>
