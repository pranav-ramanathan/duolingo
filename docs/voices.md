# Spanish pronunciation on Android

Senda can play the bundled Spanish lines without a network connection or an
installed Spanish TTS voice. Android looks up each clip at
`voice/es/<sha256>.ogg`. The lowercase hex digest covers the exact UTF-8
bytes of the displayed Spanish text. Keep accents, spaces, capitalization,
and punctuation intact. Identical strings share one clip.

## Verify the pack

Run these commands from the project root with the Spanish course, conversations,
and library present. Keep Python, models, and staging outside the checkout.

```sh
work="$(mktemp -d)"
uv venv --python 3.12 "$work/venv"
py="$work/venv/bin/python"
uv pip install --python "$py" -r tools/voices/requirements.txt
"$py" -B tools/voices/voices.py verify
"$py" -B -m unittest discover -b -s tools/voices
```

By default, the verifier requires the exact set of clips for the source text.
It compares every file with its [SHA-256 checksum](../tools/voices/SHA256SUMS),
decodes it with libsndfile, and checks the codec, channel count, sample rate,
frame count and finite sample values. Each clip must contain at least 200 ms
of audio and 50 ms of samples above 1% of full scale in absolute value.
Listen to new lines to check their pronunciation. Signal checks alone cannot
establish what was said.

If a checkout lacks the library or another content update, use
`verify --allow-unused` to check every clip listed in the manifest and
coverage of the available text. This mode cannot establish that the absent
text is covered. For a strict check against a separate set of sources, pass
`--assets /path/to/assets` to every command. That directory must have the
same layout as the table below.

To check a built APK, pass its path to the verifier. Android's
`AssetManager.openFd` needs uncompressed entries. The verifier compares
each packaged clip with the local bytes and checks the ZIP storage method.

```sh
"$py" -B tools/voices/voices.py verify --apk build/app/outputs/flutter-apk/app-release.apk
```

## Update the recordings

The [generator](../tools/voices/voices.py) reads these Spanish fields.

| Source under `assets/` | Text to speak |
| --- | --- |
| `course/es.json` | `units[].lessons[].items[].target` |
| `conversations/es.json` | `scenes[].turns[].prompt` and every string in `replies[]` |
| `library/es.json`, when present | `episodes[].lines[].text` |

For additional project-authored Spanish text, pass `--extra path.json` to
each command. Repeat the flag for multiple files. Each file must be a UTF-8
JSON array of strings, such as `["Un café, por favor.", "¿Solo o con leche?"]`.
Keep translations, hints, and labels out of the array.

Use a fresh staging directory for each update. The first command reuses
installed clips whose hashes still match. Omit `--reuse` to regenerate
everything after a voice or synthesis change.

```sh
stage="$(mktemp -d)"
nice -n 15 "$py" -B tools/voices/voices.py render --work "$stage" --reuse
"$py" -B tools/voices/voices.py verify --work "$stage"
"$py" -B tools/voices/voices.py install --work "$stage"
"$py" -B tools/voices/voices.py verify
```

Before installation, the tool rereads the source text and verifies the staged
pack. It preserves the existing Spanish pack and checksums in
`$stage/previous`, copies the replacement to
`android/app/src/main/assets/voice/es/` and updates `tools/voices/SHA256SUMS`.
Other languages stay in place. Only the Ogg clips belong in the Spanish
directory.

## Reproduce the audio

The [voice notice](../assets/licenses/voices.txt) links both model cards and
recording sources. The [Piper training data notes](https://github.com/OHF-Voice/piper1-gpl/blob/main/docs/COMMERCIAL_USE.md)
list CC0 for both DaveFX and its Flemish base voice, `nl_BE-rdh-medium`.
These designations describe the training recordings. The app ships only
speech synthesized from Senda's Spanish text. It does not include models,
training recordings or a Piper runtime.

The generator downloads only the Spanish
`es_ES-davefx-medium` model and configuration at revision
`6992629d6fdfcf57cbf19cae34e747a532a390f6` of `rhasspy/piper-voices`.
It verifies both files before use.

| Input | SHA-256 |
| --- | --- |
| `es_ES-davefx-medium.onnx` | `d2c9224e122321aac3c33343957fff4d0f465226cb74c66b0f520ca3f8c0dd07` |
| `es_ES-davefx-medium.onnx.json` | `7d82d069eccca0f87963bd23c33166fe1ef6d24a6b231543931bfe692397f256` |

Piper runs locally with two ONNX CPU threads. Each line starts a new session
seeded with the first seven hex digits of its text hash. The generator uses
`noise_scale` 0.5, `noise_w` 0.333, length scale 1.03, volume 0.78 and a 140 ms
sentence pause. FFmpeg 9.0 encodes mono Ogg Vorbis at 22,050 Hz and a nominal
48 kbps with bit-exact flags. File sizes include Ogg headers. Reproducibility
assumes the same platform and [pinned dependencies](../tools/voices/requirements.txt).

## Coverage of the 36-unit course

The course, conversations and library use 1,932 spoken lines. Repeated text
shares a file, so the pack contains 1,865 clips. The last column counts each
distinct text once, in table order.

| Source | Spoken lines | Additional distinct clips |
| --- | ---: | ---: |
| 144 lessons across 36 units | 720 | 720 |
| Prompts in 36 scenes | 204 | 203 |
| Replies in those scenes | 790 | 725 |
| 12 stories | 111 | 110 |
| 12 radio episodes | 107 | 107 |
| Total | 1,932 | 1,865 |

The update retained all 853 existing clips byte for byte and synthesized
1,012 more. The new clips add 17,698,649 bytes. The measurements below
cover the complete pack before APK packaging.

| Measurement | Result |
| --- | ---: |
| Ogg file bytes | 32,669,002 |
| Decoded mono frames | 86,192,384 |
| Total duration | 3,908.95 s |
| Shortest / median / longest clip | 0.82 / 1.94 / 5.25 s |
| Maximum absolute sample, relative to full scale | 0.969 |
| Lowest clip RMS, relative to full scale | 0.0580 |

The measurements use libsndfile 1.2.2 on macOS arm64 with Python 3.12.11.
The SHA-256 checksums matched both the installed files and the Git blobs.
A second render reproduced three existing and seven new clips byte for
byte. Listening checks covered seven new lines, including the shortest and
longest new clips and the one with the highest peak.

An independent check used ffprobe 9.0.2 to confirm mono Vorbis at 22,050 Hz
and a nominal 48 kbps for each file. FFmpeg 9.0.2 decoded all 1,865 clips
with `-xerror -err_detect explode`. Every clip had at least 6,790 samples
above 1% of full scale. The two decoders differed in length on eight reused
clips by up to 384 trailing samples (17.4 ms). Those samples were below
0.23% of full scale and followed more than 230 ms of quiet audio.

These checks cover the audio files. Playback on an Android device requires
a separate test.
