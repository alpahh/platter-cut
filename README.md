# platter-cut

this is just a private project to remove backgrounds. mostly from music player screenshots (lock screen player and the apple music share card thing) so i can paste them in stories without the wallpaper behind it

drop a screenshot in, it finds the card by itself and gives u 2 pngs:
- **exact** - the card cut out like it is
- **glass** - see through dark version with white text, cover stays solid

if it finds the wrong thing u can just drag the frame urself

mac app, swift, no libraries, nothing gets uploaded anywhere

theres also a little cli in `CutoutEngine/` if u like terminals:

```
swift run cutout screenshot.png
```

only tested with apple music on ios 27. spotify etc probably not. dont expect it to work on your stuff lol
