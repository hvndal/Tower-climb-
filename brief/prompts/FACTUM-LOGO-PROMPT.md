# Factum: put the final logo in the app

Read this whole file, then do it. The logo is a runner's head in profile with six shadows growing behind her. It replaces the old mark (a ring that almost closes, with a dot) everywhere.

## 1. App icon

1. Copy `icon/AppIcon.icon` into the Xcode project, in the app target and the Watch app target. In each target's General pane, set App Icon to `AppIcon`. Remove the old `AppIcon` asset catalog set.
2. Open it in Icon Composer. Check it against `icon/fallback-png/`: she is at the front and the shadows get lighter as they go back. If the order is reversed, drag the groups so `4-runner` is on top.
3. Check every look: default, dark, clear, tinted, and the round Watch icon. Her face must stay fully inside the shape and easy to see. In the clear and tinted looks she must be the brightest thing.
4. If the file does not open, create a new Icon Composer file and drag in the four folders from `icon/layers`. They are numbered back to front. Then set the background and the colours below.
5. Keep glass light. Her edge must stay sharp. Lower the shadow or turn off glass on the far layers if they go muddy.

| Layer | Default | Dark | Tinted |
|---|---|---|---|
| Background | #C6FF3D | #050E14 | system |
| 7-runner | #050E14 | #C6FF3D | #FFFFFF |
| 6-shadow-1-nearest | #1F4A2B | #93D030 | #BCBCBC |
| 5-shadow-2 | #45762B | #5FA12F | #949494 |
| 4-shadow-3 | #6AA22A | #347A35 | #707070 |
| 3-shadow-4 | #88C22C | #1B5A3A | #505050 |
| 2-shadow-5 | #9ED72F | #0F3F33 | #363636 |
| 1-shadow-6-farthest | #B4EC33 | #0A2A24 | #1E1E1E |

## 2. Inside the app

- **Launch and onboarding:** `logo/logo-on-dark.svg` over the dark photo.
- **Lime backgrounds:** `logo/logo-on-lime.svg`.
- **Small spots (under about 44 pt high):** `logo/share-mark.svg`, the lime tile. Never use the runner without the tile this small: without it she stops reading as a face.
- **One colour only** (widgets, the Lock Screen, Watch complications, Siri snippets): the `one-colour` files as template images.
- **Share cards and recaps:** the lime tile plus "Factum" in white, in the same places as before. Same switch to show or hide it.
- Import SVGs with Preserve Vector Data on. VoiceOver label: "Factum". Mark her as decorative where the name is already next to her.

## 3. Rules

- Do not redraw, flip, stretch, recolour or rotate her. She always runs to the right.
- Keep clear space around the logo of at least the height of the "a" in Factum.
- The lime rings traced around landmarks in recaps stay. They show laps. Only the old ring logo goes.

## 4. Finish

- Older design pictures (such as `onboarding.png`) still show the ring logo. Use this logo instead.

- Search the project for the old ring mark and remove it: assets, SwiftUI shapes, widgets, Watch, share cards, previews and tests.
- Build for iPhone and Watch. Take screenshots of the Home Screen in each look, onboarding, the three share formats and a widget, and compare them with `logo-board.png`.
- List anything you could not check.
