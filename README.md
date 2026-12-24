<div align="center">

# AniniTools

### Your phone's hidden superpowers, in one app.

**Flashlight · Concert Mode · Strobe · Microphone Level · Tuner · Spirit Level · Compass · Magnetic Field — and a full lab of real-time sensors.**

AniniTools brings your phone's lights and available sensors into one toolkit — for a concert, a walk, a surface check or a sensor experiment.

<br/>

<a href="https://apps.apple.com/us/app/sound-meter-level-tools/id6755042830">
  <img src="https://developer.apple.com/assets/elements/badges/download-on-the-app-store.svg" alt="Download on the App Store" height="56"/>
</a>
&nbsp;&nbsp;
<a href="https://play.google.com/store/apps/details?id=anini.aninitools">
  <img src="https://play.google.com/intl/en_us/badges/static/images/badges/en_badge_web_generic.png" alt="Get it on Google Play" height="56"/>
</a>

<br/><br/>

![Platform](https://img.shields.io/badge/iOS%20%7C%20Android-black?style=flat-square)
![Price](https://img.shields.io/badge/Price-Free-brightgreen?style=flat-square)
![Optional reports](https://img.shields.io/badge/Privacy-Reports%20off%20by%20default-blue?style=flat-square)

</div>

---

## Why people keep AniniTools on their home screen

🔦 **The brightest, fastest flashlight** — one tap to torch. Plus a full-screen color light when you need a glow, not a beam.

🎶 **Own the concert** — scrolling custom text in any color, beat-synced strobe, and flash patterns that turn your phone into the loudest fan in the crowd.

🔊 **Microphone Level & Tuner** — compare the recorded signal, and tune an instrument by its pitch. The microphone is not calibrated to measure physical sound pressure or hearing safety.

📐 **Spirit Level & Compass** — hang the shelf straight, find magnetic north. The tools you wish you had exactly when you need them.

🧲 **Magnetic Field** — view changes near magnetic objects. Detection depends on the object and your device; it cannot find every metal or wall stud.

📊 **A real sensor lab** — live, graphed readouts for accelerometer, gyroscope, magnetometer, GPS, barometer, proximity, and battery. Great for makers, students, and the endlessly curious.

⛰️ **Altitude & Vibration estimate** — view pressure/GPS altitude and a motion-based vibration estimate. These are not equipment diagnostics.

> **One app. A dozen tools. Zero clutter.**

---

## See it in action

<div align="center">

| | | |
|:-:|:-:|:-:|
| <img src="screenshot/android/light.png" width="200" alt="Light page with the flashlight on"/> | <img src="screenshot/android/level.png" width="200" alt="Spirit level"/> | <img src="screenshot/android/concert.png" width="200" alt="Concert mode showing a sign"/> |
| <img src="screenshot/android/compass.png" width="200" alt="Compass"/> | <img src="screenshot/android/sensors.png" width="200" alt="Sensors page with live tiles"/> | <img src="screenshot/android/magnetic.png" width="200" alt="Magnetic field"/> |

</div>

---

## Everything inside

| Lights & Show | Measure & Build | Sensor Lab |
|---|---|---|
| Instant flashlight, strobe | Microphone signal level | Accelerometer |
| SOS with your own message | Spirit level (2D bubble) | Gyroscope |
| Red light, full-screen color light | Compass + coordinates | Magnetometer |
| Concert scrolling text | Magnetic field, tuner | GPS / location |
| Beat-synced torch | Altitude calculator, my location | Barometer (pressure) |
| Auto-off timer | Vibration estimate, acceleration meter | Proximity, battery |

---

## Built for trust

- **Free to download.**
- **No account, no sign-up.** Open the app and go.
- **Optional reports start off.** Sensor readings and messages are processed locally. Privacy lets you choose whether Google receives use and crash reports. Read the [English and Bahasa Malaysia policy](docs/privacy.html).

---

<div align="center">

### Ready to unlock your phone?

<a href="https://apps.apple.com/us/app/sound-meter-level-tools/id6755042830">
  <img src="https://developer.apple.com/assets/elements/badges/download-on-the-app-store.svg" alt="Download on the App Store" height="50"/>
</a>
&nbsp;&nbsp;
<a href="https://play.google.com/store/apps/details?id=anini.aninitools">
  <img src="https://play.google.com/intl/en_us/badges/static/images/badges/en_badge_web_generic.png" alt="Get it on Google Play" height="50"/>
</a>

</div>

---

<details>
<summary><h2>For developers</h2></summary>

AniniTools is a cross-platform **Flutter** app (Android + iOS) using an MVVM architecture with `provider` for state management. Sensor access is built on `sensors_plus`, `geolocator`, `battery_plus`, `torch_light`, and `record` for audio; `lib/services/pitch_detector.dart` finds the pitch. Colours, sizes and type live in `lib/theme/`, the shared UI parts and live graphs in `lib/widgets/kit/`.

### Run locally

```bash
flutter pub get
flutter run            # Android or iOS device/simulator
flutter run --dart-define=DEMO=true   # sample readings, for a simulator without sensors
```

### Build releases

```bash
flutter build appbundle --release # Android (Play Store)
flutter build ios --release       # iOS
```

### Project layout

```
lib/
├── models/        # data models + SharedPreferences wrapper
├── viewmodels/    # ChangeNotifier business logic
├── views/         # UI screens (flashlight, sensors, tools, compass)
├── services/      # light, sensors and audio
├── theme/         # colours, sizes, type and page motion
├── widgets/       # shared parts (kit/) and the sign styles (text_styles/)
├── data/          # dot-matrix font
└── utils/         # number formats and reading history
```

**Verified toolchain:** Flutter 3.47.4 / Dart 3.13.3. Android minSdk 24 / target 36 · iOS 15+.

> Note: Firebase config (`firebase_options.dart`, `google-services.json`, `GoogleService-Info.plist`) and signing keys are intentionally not committed. Provide your own via `flutterfire configure` to build the Firebase-backed features.

</details>

## License

MIT — see [LICENSE](LICENSE).
