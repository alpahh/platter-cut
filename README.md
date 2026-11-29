# platter-cut

this is just a private project to remove backgrounds. mostly from music player screenshots (lock screen player and the apple music share card thing) so i can paste them in stories without the wallpaper behind it

drop a screenshot in, it finds the card by itself and gives u 2 pngs:
- **exact** - the card cut out like it is
- **glass** - see through dark version with white text, cover stays solid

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

left is the screenshot i dropped in, then what comes out. the results are actually transparent, i just put them on white here so u can see them

### normal player

<table>
<tr><th>screenshot</th><th>exact</th><th>glass</th></tr>
<tr>
<td><img src="docs/examples/1-full-player-screenshot.jpg" width="200"></td>
<td><img src="docs/examples/1-full-player-exact.png" width="300"></td>
<td><img src="docs/examples/1-full-player-glass.png" width="300"></td>
</tr>
</table>

### with a notification under it

notifications dont bother it, it only takes the player

<table>
<tr><th>screenshot</th><th>exact</th><th>glass</th></tr>
<tr>
<td><img src="docs/examples/2-full-player-notification-screenshot.jpg" width="200"></td>
<td><img src="docs/examples/2-full-player-notification-exact.png" width="300"></td>
<td><img src="docs/examples/2-full-player-notification-glass.png" width="300"></td>
</tr>
</table>

### big cover

when u tap the cover it gets big and the player has no little picture anymore. thats fine, u just get the player without it

<table>
<tr><th>screenshot</th><th>exact</th><th>glass</th></tr>
<tr>
<td><img src="docs/examples/3-big-cover-screenshot.jpg" width="200"></td>
<td><img src="docs/examples/3-big-cover-exact.png" width="300"></td>
<td><img src="docs/examples/3-big-cover-glass.png" width="300"></td>
</tr>
</table>

### ⚠️ dont do this: player on top of the cover

<table>
<tr><th>screenshot</th><th>exact</th><th>glass</th></tr>
<tr>
<td><img src="docs/examples/4-big-cover-overlap-screenshot.jpg" width="200"></td>
<td><img src="docs/examples/4-big-cover-overlap-exact.png" width="300"></td>
<td><img src="docs/examples/4-big-cover-overlap-glass.png" width="300"></td>
</tr>
</table>

see how the player goes into the cover here? it should **not** look like that. the player is see through, so the cover shines through it and around the top edge and that messes with the transparency (u get the cover colors + a dark line at the top in the exact one). glass hides most of it but its still not clean

happens when a notification pushes the player up. clear the notification or take the screenshot again so theres a gap between the cover and the player, like in the big cover one above

### tiny screenshot

works on small ones too (like when u send it thru a messenger) but it looks blurry ofc. use the full size screenshot if u can

<table>
<tr><th>screenshot</th><th>exact</th><th>glass</th></tr>
<tr>
<td><img src="docs/examples/5-small-screenshot-screenshot.jpg" width="200"></td>
<td><img src="docs/examples/5-small-screenshot-exact.png" width="300"></td>
<td><img src="docs/examples/5-small-screenshot-glass.png" width="300"></td>
</tr>
</table>
