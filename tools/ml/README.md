# SafeZoneDetector.mlpackage

The object detector embedded in the app (`life-triangle/Resources/ML/SafeZoneDetector.mlpackage`).
The experimental scanner uses it (Debug builds, Settings → Developer → Scanner; the app scans with
Apple's RoomPlan). Its boxes vote on the voxels of ARKit's fused LiDAR mesh, and the objects
themselves, with their edges, come from that geometry (see `life-triangle/Services/SpatialScan/`:
`MeshMap`, `ObjectSegmenter`, `BoxFitter.meshBox`, `SceneObjectTracker`). With that scanner
selected, Settings → Developer → Save Scan Data records a scan's mesh voxels, votes, and planes (no
images) so object finding can be replayed offline with `ScanCapture.replay()`. Inference runs
entirely on device, on the Neural Engine where available. The app makes no network calls.

## The model

| | |
|---|---|
| Architecture | [D-FINE](https://github.com/Peterande/D-FINE) (ICLR 2025), HGNetv2-B2 backbone ("M" size), real-time DETR |
| Training data | [Objects365](https://www.objects365.org/) v2: 365 everyday categories, 1.7 M images, pretrained weights `dfine_m_obj365.pth` |
| Accuracy (upstream) | 38.6 AP on Objects365 val (D-FINE-S: 31.0, so M was chosen) |
| Input | 640 × 640 RGB, stretched (not letterboxed), 0–1 |
| Outputs | `scores` [1, 300, 366]: sigmoid class probabilities per query (index = Objects365 category id, 0 unused); `boxes` [1, 300, 4]: cx, cy, w, h, normalized |
| Precision | fp16 compute, int8 per-channel weights: 19 MB (fp16 weights: 38 MB). Detections match fp16 to about ±0.02 score |
| Speed | 58 ms per frame on an M1 Mac via Core ML (all compute units) |

The app reads 29 of the 365 classes (`DetectionTaxonomy.swift`): furniture and appliances
RoomPlan also knows (beds, sofas, chairs, tables, desks, cabinets, shelves, nightstands,
refrigerators, ovens, stoves, washers, dishwashers, sinks, toilets, bathtubs, TVs). It also reads
earthquake hazards RoomPlan has no category for: **lamps, mirrors, pictures, clocks, boards,
wall-mounted air conditioners, pendant lights, chandeliers, ceiling fans, and pianos**.

Why D-FINE: it is Apache-2.0, has public Objects365 weights covering those hazard classes, and
needs no NMS. Alternatives considered:
- Ultralytics YOLO and YOLOE (AGPL-3.0) and YOLO-World (GPL-3.0): copyleft, so they can't ship in a closed-source app.
- Apple's Cubify Anything / CuTR (research-only model terms): its boxes are class-agnostic.
- RF-DETR (Apache-2.0): only COCO weights, and COCO has no lamp, mirror, or shelf classes.

## What the detector can't see: stairs and fireplaces

Objects365 has no class for **stairs** or **fireplaces**. RoomPlan finds both, and the safety engine
needs them: stairs are never a protection area, and a fireplace gets a 1 m burn and fall clearance.

**Stairs are found from geometry, without the model** (`StairEstimator.swift`, fed the same ARKit
planes as the walls). ARKit's LiDAR plane detection reports each tread as its own small horizontal
plane. Three or more shallow planes that overlap side to side and climb in equal steps become one
flight, sized and turned to the run. A step must rise about 15–20 cm (13–23 cm accepted) and go
about 25–30 cm (20–40 cm), stay within 3.5 cm and 8 cm of the flight's own step, and keep two rises
plus a going between 52 and 74 cm, the stride rule stairs are built to. Shelves (stacked straight
up), furniture tops (uneven steps), and ladders (too steep) don't pass. One tread missed between
found ones, and up to two between the floor and the nearest found one, are filled in. Treads are
kept out of the floor estimate, so a stairwell going down doesn't lower the room's floor.
Limits: only straight flights (winders and spiral stairs are missed), and only what was seen. From
the bottom of a flight, treads above eye level show only their risers, so the box can stop short
of the top.

**Fireplaces are not detected.** Each option was evaluated and none is reliable:
- ARKit's plane classification and its LiDAR mesh classification both stop at none, wall, floor,
  ceiling, table, seat, window, and door.
- No Objects365 class is a usable proxy. The nearest are Oven, Gas stove, Radiator, Extractor,
  Candle, Lantern, and Lighter. Fireplaces in Objects365 images were left unannotated, so the
  detector learned them as background: an Oven or Gas stove hit on one would be chance, and
  candles and lanterns stand anywhere. (This was judged from the label set and the dataset's
  annotation, not by running the detector on fireplace photos.)
- Geometry alone can't tell a firebox recess and a mantel from TV niches, built-in shelving, and
  wall shelves, and a free-standing wood stove has neither.

So the experimental scanner's description recommends Apple RoomPlan for a room with a fireplace. Finding them on
device would need a detector trained with a fireplace class.

## Rebuilding it

Requires Python 3.11, `torch==2.7.0`, `torchvision==0.22.0`, and `coremltools==9.0` (the newest
torch coremltools 9 is tested with). Also install D-FINE's requirements (`pyyaml scipy
faster-coco-eval calflops transformers loguru tensorboard`).

```bash
git clone --depth 1 https://github.com/Peterande/D-FINE.git
curl -LO https://github.com/Peterande/storage/releases/download/dfinev1.0/dfine_m_obj365.pth
python convert_detector.py convert --dfine D-FINE --weights dfine_m_obj365.pth --out SafeZoneDetector.mlpackage
# Compare Core ML against PyTorch on your own photos:
python convert_detector.py check --dfine D-FINE --weights dfine_m_obj365.pth --mlmodel SafeZoneDetector.mlpackage --images room.jpg
```

The script makes two conversion-only changes: `nn.MultiheadAttention` is written as plain matmuls,
and D-FINE's integral layer uses a matrix product. Both compute exactly the same thing; coremltools
can't convert the originals. It exports with `torch.export`, so all feature-map sizes are fixed at
640 × 640.

## Licenses

- D-FINE code and the conversion: Apache License 2.0. Copyright (c) 2024 The D-FINE Authors.
  Modified from RT-DETR, Copyright (c) 2023 lyuwenyu.
  <https://github.com/Peterande/D-FINE/blob/master/LICENSE>
- The weights were trained on Objects365. D-FINE's README notes that Objects365-trained checkpoints
  may also be subject to the dataset's terms. Review those terms before a commercial release.
- `life-triangleTests/DetectorFixtureRoom.jpg`: "The living room that needs houseplants",
  Wikimedia Commons, CC0.
