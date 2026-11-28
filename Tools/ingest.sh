#!/bin/zsh
# Build the ingest tool against the app's own model code and run it.
# Same files the phone uses, so a number it prints is the number the app
# would show.
set -e
cd "$(dirname "$0")/.."
OUT=/tmp/bowliq-ingest
swiftc -O -swift-version 6 -parse-as-library \
  -target arm64-apple-macosx14.0 \
  Tools/ingest.swift \
  Sources/Model/Pose.swift \
  Sources/Model/PoseExtractor.swift \
  Sources/Model/ClipArchive.swift \
  Sources/Model/DeliveryDetector.swift \
  Sources/Model/Kinematics.swift \
  Sources/Model/Analysis.swift \
  Sources/Model/Units.swift \
  Sources/Model/Pose3D.swift \
  -o "$OUT"
"$OUT" "$@"
