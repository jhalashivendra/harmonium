# Harmonium for Mac

Play a harmonium with your Mac keyboard. On supported MacBooks, gently moving the lid pumps the bellows. You can also hold the space bar for air or let the app supply it automatically.

![Harmonium playing Sa, Ga and Pa with the double reeds selected](docs/chord.png)

## Build and open the app

Use an Apple silicon Mac running macOS 15 or later with the macOS Command Line Tools and Swift 6.4. The app runs locally without network, microphone or global keyboard access.

```sh
git clone https://github.com/jhalashivendra/harmonium.git
cd harmonium
./build.sh && open Harmonium.app
```

## Play your first note

1. Hold **Space** and press **Q** to play Sa. Add **E** and **T** to play the chord shown above.
2. For a scale, keep holding **Space** and play **Q W E R T Y U I** in order for Sa Re Ga Ma Pa Dha Ni Sa.
3. To try the bellows, select **Hinge**, release **Space**, hold **Q** and gently move the screen a few degrees. Watch the air gauge rise. Movement in either direction adds air. Keep the lid comfortably open and never force it.

Notes fade as the stored air runs out, and chords use more air. Choose **Auto** to play with both hands. If the hinge is unavailable, the app supplies air automatically and checks for reconnection.

## Keyboard and controls

| Control | What it does |
| --- | --- |
| Z X C V B N M , | Lower octave, ending on the same Sa as Q |
| S D G H J | Lower black keys |
| Q W E R T Y U I | Upper octave |
| 2 3 5 6 7 | Upper black keys |
| Click or drag | Play the on-screen keys |
| ← and → | Shift the keyboard by one octave, up to two in either direction |
| Esc | Release every note and clear stored air |

Shortcuts follow physical QWERTY key positions while Harmonium is focused. Switching away stops the sound. The speaker button mutes and unmutes.

**Tonic** sets Sa. **Sargam** shows a dot below the lower octave and above the high Sa. Lowercase re, ga, dha and ni mark komal notes. Ma♯ is tivra Ma. **A B C** shows the sounding Western pitches after transposition. **Double** adds a slightly detuned second synthesized reed.

## Troubleshooting

- If keys light up in silence, check the air gauge, the in-app volume and your Mac's output. Try holding Space and Q together. If audio is unavailable, select an output in System Settings and click **Retry audio**.
- Hinge mode uses a read-only [IOKit feature report](https://developer.apple.com/documentation/iokit/1588659-iohiddevicegetreport) from the built-in sensor. The [lid report format](https://github.com/deepakness/LidAngle) is undocumented by Apple. Some models and restricted environments cannot read it. No calibration, elevated privileges or changes to normal lid sleep are required.

## Development and tests

`./build.sh` compiles an optimized executable, assembles the app bundle and applies a local ad hoc signature. Reopen the app to pick up a new build.

- `./test.sh` runs deterministic key, bellows and offline audio checks.
- `./test.sh --window` also uses a normal macOS desktop session to test the window, keyboard events, audio output initialization and hinge status. Test notes are muted. App-only snapshots go in `.build/`.
- `Tools/CheckHinge.swift` contains instructions for a four-second sensor check. The icon generation commands are in `Tools/MakeIcon.swift`.
