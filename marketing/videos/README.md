# Doula marketing videos

Vertical videos (1080×1920, 60 fps, 20–35 seconds) for Instagram, TikTok and YouTube Shorts. Each one is drawn in code with [Remotion](https://www.remotion.dev), so a changed line, colour or price means a new render instead of a new edit.

## Render

```sh
npm install
python3 -m venv .venv && .venv/bin/pip install -r audio/requirements.txt
.venv/bin/python audio/build_voice.py <models dir>   # narration and word timings
PATH="$PWD/.venv/bin:$PATH" npm run assets           # photos, music and sound effects
npm run render -- 03 04                              # no ids renders everything into out/
npm run verify                                       # size, length, loudness
```

The models directory needs `kokoro-v1.0.onnx` and `voices-v1.0.bin` from the [kokoro-onnx `model-files-v1.0` release](https://github.com/thewh1teagle/kokoro-onnx/releases/tag/model-files-v1.0). `ffmpeg` must be installed. Set `REMOTION_BROWSER` to use a particular Chrome.

`npm run studio` opens a live preview. `npm run stills -- sheet.png 03@0,3.2 04@5` makes a contact sheet, and `screens@0,1,2` shows the rebuilt app screens one by one. `node taps.mjs 03` reports which button every fingertip lands on. `DRAFT=1 node render.mjs 03` writes a small silent draft in seconds.

## The app screens and their data

The screens in `src/app.tsx` follow the SwiftUI views in `App/`, with the same wording, sizes and colours. They are drawn, not recorded. When a view changes, change its twin here. The timeline has the app's three styles: `<Home graph={{style: 'line' | 'contours' | 'bars'}} />`.

Two type voices, so it is clear what is app and what is video: the screens use Source Serif 4 and Inter, the closest free matches to the app's New York and SF Pro. The captions, illustrations and the Doula name on the end card use Urbanist.

The numbers on them come from the app's own `BurnoutCore`. `appdata/` feeds it an invented calendar and synthetic heart rates, and writes the timeline, peaks, triggers and move suggestions it returns:

```sh
swift run --package-path appdata AppData > src/app-data.json   # on a Mac
```

## Where things are

| Need | File |
| --- | --- |
| Words, pacing and music for each video | `scripts.json` |
| Scenes | `src/videos/` |
| Illustrated openings and stories | `src/props.tsx` |
| App screens, rebuilt from the SwiftUI views | `src/app.tsx` |
| Data on those screens | `appdata/`, `src/app-data.json` |
| Captions and camera moves | `src/film.tsx` |
| Colours, type and motion | `src/lib.tsx` |
| Logo, end card and the stone character | `src/brand.tsx` |
| Sound mix | `src/Root.tsx` |
| Narration, music and sound effects | `audio/` |

After changing spoken words in `scripts.json`, run `build_voice.py <models dir> <id>` and then `build_music.py <id>`: scenes and music both follow the new timings.

## Rules the videos keep

- One story per video, 20 to 35 seconds. Every spoken line changes what the screen shows.
- The hook is on screen in the first frame. The end card is the logo only, and the invitation to join the waitlist goes in the caption.
- Doula helps people spot patterns and protect recovery time. Never say it prevents, diagnoses or treats anything.
- App screens use the app's own wording and only show things the app can do. Names, meetings, times and heart rates in them are examples.
- Quotes are paraphrased. Say “people wrote” or “burnout stories”, never the site they came from.

## Credits and licences

- [Remotion](https://github.com/remotion-dev/remotion/blob/main/LICENSE.md) is free for individuals, non-profits and companies of up to three people. Larger companies need a paid licence.
- The narrator is a computer voice, [Kokoro](https://huggingface.co/hexgrad/Kokoro-82M) (Apache 2.0).
- Music and sound effects are synthesised by `audio/build_music.py`. No samples are used.
- Urbanist, Source Serif 4 and Inter are under the SIL Open Font License. Photos are CC0, listed in [photo credits](../../docs/photo-credits.md).
