# Senda

Senda is an independent Flutter app for Android. Its only course teaches Spanish with instructions in English. Lessons and pronunciation audio work offline. Senda saves your progress on your device.

[GitHub releases](https://github.com/pranav-ramanathan/duolingo/releases) · [Build for Android](docs/android-build.md) · [Run the tests](verification/README.md)

| Lesson path | Timed matching | Guided call |
| :---: | :---: | :---: |
| [<img src="docs/screenshots/path.png" width="250" alt="The first unit, Order at a café, with the next lesson marked Start">](docs/screenshots/path.png) | [<img src="docs/screenshots/match.png" width="250" alt="Five Spanish café phrases to match with their English translations">](docs/screenshots/match.png) | [<img src="docs/screenshots/call.png" width="250" alt="Senda's fox asks in Spanish if this is your first visit to the book club">](docs/screenshots/call.png) |

These unedited 1080 × 2340 screenshots show Senda candidate 2 on the [Galaxy S24 emulator profile](verification/device/README.md). The emulator runs stock Android without Samsung One UI.

## Practice offline

Install the APK on Android 7.0 or later. Start with **Order at a café** and follow the path through 144 lessons in 36 units. Open **Practice** to review mistakes, listen to **Stories**, or try **Radio**.

Guided calls follow scripts. You can type a reply or choose a suggested answer. Voice input requires on-device Spanish speech recognition. League rivals are simulated and have fixed scores.

## Verification first

Before implementing a feature, describe what a learner should be able to do and write a repeatable check. Run it before and after the change. Include the steps, results, and any untested cases in the pull request.

Run `python3 -B verification/content/validate.py` for the [Spanish content checks](verification/content/README.md) and lesson counts. Use the [APK checks](verification/release/README.md) to verify a build and its audio pack.

## Sources and credits

Senda adapts lesson controls and the path calculation from Fluento under the MIT license. Nunito uses the SIL Open Font License 1.1. See the [source credits and license notices](docs/attribution.md) and [Piper voice credits](assets/licenses/voices.txt).

The [project research](research/README.md) explains why Senda uses Flutter. [Public Duolingo screenshots](research/reference.md) span several versions and serve only as approximate layout references. Duolingo does not sponsor or endorse Senda.

Created in [T3 Code](https://t3.codes).
