# platter-cut

this is just a private project to remove backgrounds. mostly from music player screenshots (lock screen player and the apple music share card thing) so i can paste them in stories without the wallpaper behind it

drop a screenshot in, it finds the card by itself and gives u a see through **glass** png: dark tint, white text, cover stays solid

(theres also an exact cutout with the real background, turn on **Advanced mode** in Settings (⌘,) if u want it)

if it finds the wrong thing u can just drag the frame urself

mac app, swift, no libraries, nothing gets uploaded anywhere

## download

**[download Cutout.dmg](https://github.com/alpahh/platter-cut/releases/latest/download/Cutout.dmg)** (needs macOS 26 or newer, works on apple silicon + intel)

open the dmg and drag Cutout into Applications

first time u open it mac will say it cant verify the app, thats bc i dont pay apple 99€ a year lol. its fine:
1. open Cutout once, click **Done** on the warning
2. go to **System Settings → Privacy & Security**, scroll down, click **Open Anyway** next to Cutout
3. open it again and confirm

if it says the app is **damaged** instead, run this once in terminal and try again:

```
xattr -dr com.apple.quarantine /Applications/Cutout.app
```

theres also a little cli in `CutoutEngine/` if u like terminals:

```
swift run cutout screenshot.png
```

i tested with apple music on ios 27. dont expect it to work on your stuff lol

## examples

left is the screenshot i dropped in, right is what comes out. its actually transparent, i just put it on white here so u can see it

### normal player

<table>
<tr><th>screenshot</th><th>glass</th></tr>
<tr>
<td><img src="docs/examples/1-full-player-screenshot.jpg" width="200"></td>
<td><img src="docs/examples/1-full-player-glass.png" width="420"></td>
</tr>
</table>

### with a notification under it

notifications dont bother it, it only takes the player

<table>
<tr><th>screenshot</th><th>glass</th></tr>
<tr>
<td><img src="docs/examples/2-full-player-notification-screenshot.jpg" width="200"></td>
<td><img src="docs/examples/2-full-player-notification-glass.png" width="420"></td>
</tr>
</table>

### big cover

when u tap the cover it gets big and the player has no little picture anymore. thats fine, u just get the player without it

<table>
<tr><th>screenshot</th><th>glass</th></tr>
<tr>
<td><img src="docs/examples/3-big-cover-screenshot.jpg" width="200"></td>
<td><img src="docs/examples/3-big-cover-glass.png" width="420"></td>
</tr>
</table>

### player pushed into the cover

if a notification pushes the player up into the artwork, doesnt matter, it still comes out transparent. the glass covers up whatever is behind the player (only the exact cutout from advanced mode shows a bit of the cover through it)

<table>
<tr><th>screenshot</th><th>glass</th></tr>
<tr>
<td><img src="docs/examples/4-big-cover-overlap-screenshot.jpg" width="200"></td>
<td><img src="docs/examples/4-big-cover-overlap-glass.png" width="420"></td>
</tr>
</table>

### tiny screenshot

works on small ones too (like when u send it thru a messenger) but it looks blurry ofc. use the full size screenshot if u can

<table>
<tr><th>screenshot</th><th>glass</th></tr>
<tr>
<td><img src="docs/examples/5-small-screenshot-screenshot.jpg" width="200"></td>
<td><img src="docs/examples/5-small-screenshot-glass.png" width="420"></td>
</tr>
</table>
