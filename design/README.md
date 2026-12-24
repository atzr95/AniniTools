# AniniTools design

One pocket app with every phone tool. People open it for a few seconds, often with one hand, often in the dark, to do one job.

## Approved

All by the owner on 2026-12-23.

- Two pages, Light and Sensors: "all the sensor stuff is on another page".
- Colour, and the full tool names: "make it as is more colorful and not so plain".
- The bold look: "Bold".
- The final drawing, with seven tool tiles, Sensor check and About: "ok this is good".

The first iPad main page was rejected the same day: Spirit level and Compass were too tall, and the light button looked out of place. The new one is approved ("looks better"). It is one grid: the light on top with its controls under it, normal tiles below, every row in line with a row on the right.

A grey-only look was rejected.

## Open the pages

From the project root run `python3 -m http.server 8743 -b 127.0.0.1 -d design`, then open http://127.0.0.1:8743/

| Path | What it is |
|---|---|
| `app/` | The clickable drawing. It decides layout, spacing, colour and words. Values are in `app/tokens.css`. |
| `kit/` | Every part with its states, the dialogs and the motion. It draws with the code of `app/`. Where the two differ, the kit is newer. |
| `approved/` | Pictures of the screens. 390 is a phone, 820 a tablet. Git keeps two of them; open `app/` for the rest. |
| `kit.json` | The approval record for scripts. |

Add `?still` to stop the live values, `?notorch`, `?low` or `?fail` to see a phone without a torch, an empty battery or a report choice that cannot be saved.

## Rules of the look

1. One main thing on a screen: the light, or one big answer with one line under it.
2. Every tool screen has the same order: answer, instrument, facts, controls, actions.
3. Each tool has one colour, always with its icon and full name. Its tile is filled with it, and the open tool fills the whole screen with it, a little darker. Sheets, Sensor check and Concert mode stay dark grey.
   A tile grows into its tool in 440 ms: the colour, the name, the number and the instrument travel, the rest rises in after them.
4. Yellow belongs to the light. Good and bad always come with an icon and a word.
5. Dark only. Dark grey, not near black; only the Concert stage is black. No gradient, no glow.
6. Few words. Explanations are behind the info button. Sentence case, no middle dots.
7. No box inside a box. Space first, then a line, then a box.
8. Gaps are 4, 8, 12, 16, 24, 32 or 48. A gap inside a part is never larger than the gap around it.
9. Touch targets are 48 or more. Two different actions stand 24 apart. The main action is near the thumb.
10. The font of the phone, 13 or larger. All digits have one width, so a live number moves nothing.
11. Contrast is 4.5 for text and 3 for controls.
12. Material Icons, and three of our own in the same style: level, magnet, tuning fork. They are in `assets/icons/`; `build.py` there makes the font of the app.

## Polish

2026-12-23, "check if anything looks like AI slop and fix it". An independent reviewer looked at 69 pictures. Verdict: not a template look; the weak spots were at the edges. Fixed:

- Icons that meant something else: Spirit level, Magnetic field, Tuner, Proximity.
- The iPhone app icon was a blurred enlargement. It is the same campfire, drawn sharp. The start screen is dark, not white.
- The Concert show fills the screen, turned along the long side of the phone.
- The stock Material colours in the colour picker, and templates with an emoji on both sides.
- Stiff or double words: "Magnetic north, excellent GPS", "GPS, 216.3 ft", "Sensitivity 160", "Some changes are not saved yet".
- Reset looked switched off. "Accurate" had no tick. The page with the tab Sensors was called Tools.
- Charts on a tablet are at most three quarters as high as wide.

Kept against the review: the crossed-out torch for "off", dBFS on Microphone level, the name AniniTools in About.

Approved on 2026-12-23 ("Design is okay now. Go ahead and build it in the actual app."): a tool fills the screen with its colour, each tool has its own large instrument (`app/instruments.js`), the tile grows into the tool, and our own animated icons for the five light modes. Asked for on 2026-12-23: "the compass is too plain", "make it better". The app logo stays the campfire.

## Where each feature lives

| Place | Features |
|---|---|
| Light | Light on and off, Normal, Strobe 1 to 20 Hz, SOS with its message, Red light, Screen light with colour and brightness, auto-off with the time left. Without a torch only Red and Screen. |
| Light, tiles | Spirit level, Compass, Concert mode |
| Sensors, tiles | Magnetic field, Microphone level, Altitude calculator, Tuner, Vibration analyzer, My location, Acceleration meter |
| Sensors, last row | Sensor check: battery, total magnetic field, sound pitch, GPS, acceleration, orientation, gyroscope, proximity, pressure |
| Sensors, info button | About: Privacy & data with the report switch, What is shared, Privacy policy in English and Malay, support, version |
| Every tool, top bar | Back, info with the guides and tables, light |
| Spirit level | Angle, pitch, roll, Calibrate, Reset |
| Compass | Heading, direction, tilt dot, place, Calibrate. Magnetic north |
| Concert mode | Preview, message, 6 styles, colours, templates with favourites, motion and size, beat, full screen |
| Magnetic field | Change, strength, baseline, highest change, chart, sensitivity, sound and vibration, Calibrate, Reset |
| Microphone level | Signal level, pitch, average, recent peak, chart, Reset. Not a hearing safety reading |
| Altitude calculator | GPS and barometer height, difference, pressure, trend, forecast, sea level, reference heights, Match GPS, Reset |
| Tuner | Note, cents, frequency. A guide, A4 = 440 Hz |
| Vibration analyzer | Level, average, peak, frequency estimate, 2 charts, Reset |
| My location | Coordinates, accuracy, height, speed, way you move, Copy. No map |
| Acceleration meter | Acceleration, speed, peaks, 2 charts, Reset |

## Open

- NOT CHECKED in the drawing: a real phone, large text, a screen reader, Android fonts. Check these in the app.