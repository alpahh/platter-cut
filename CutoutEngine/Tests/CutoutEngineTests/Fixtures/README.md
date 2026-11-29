# real screenshot fixtures

drop real screenshots here to test against. for each one add a json file next to it:

```json
{
  "screenshot": "lock-player-01.png",
  "expected": "lock-player-01-cut.png",
  "type": "lockScreenPlayer",
  "x": 63, "y": 1530, "width": 1080, "height": 600,
  "radius": 66,
  "cornerStyle": "continuous",
  "iOS": "27.1",
  "device": "iPhone 17 Pro",
  "minIoU": 0.99
}
```

- `rect` values are pixels, top-left origin
- `expected` is optional (a hand-cut png). it gets compared by alpha IoU, not pixel for pixel, cause hand cuts never match exactly
- `type` is lockScreenPlayer / fullCover / shareCard
- `minIoU` defaults to 0.99, tune it once there are real ones
