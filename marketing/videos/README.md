# Doula marketing videos

Vertical videos (1080×1920, 60 fps, 9–12 seconds) for Instagram, TikTok and YouTube Shorts. Each one is drawn in code with [Remotion](https://www.remotion.dev), so a changed line, colour or price means a new render instead of a new edit.

## Render

```sh
npm install
python3 -m venv .venv && .venv/bin/pip install -r audio/requirements.txt
.venv/bin/python audio/build_voice.py <models dir>   # narration and word timings
PATH="$PWD/.venv/bin:$PATH" npm run assets           # photos, music and sound effects
npm run render -- 6.1 6.2                            # no ids renders everything into out/
npm run verify                                       # size, length, loudness
```

The models directory needs `kokoro-v1.0.onnx` and `voices-v1.0.bin` from the [kokoro-onnx `model-files-v1.0` release](https://github.com/thewh1teagle/kokoro-onnx/releases/tag/model-files-v1.0). `ffmpeg` must be installed. Set `REMOTION_BROWSER` to use a particular Chrome.

`npm run studio` opens a live preview. `npm run stills -- sheet.png 6.1@0,3.2 1.1@5` makes a contact sheet.

## Where things are

| Need | File |
| --- | --- |
| Words, pacing and music for each video | `scripts.json` |
| Scenes, one file per content pillar | `src/videos/` |
| Colours, type, captions and motion | `src/lib.tsx` |
| Logo, end card and the stone character | `src/brand.tsx` |
| App screens, rebuilt from the SwiftUI views | `src/ui.tsx` |
| Sound mix | `src/Root.tsx` |
| Narration, music and sound effects | `audio/` |

After changing spoken words in `scripts.json`, run `build_voice.py <models dir> <id>` and then `build_music.py <id>`: scenes and music both follow the new timings.

## Rules the videos keep

- At most 20 words, counting the hook, the voice-over and on-screen text that isn't a subtitle. Words inside app screens and props don't count.
- The hook is on screen in the first frame. The end card is the logo only, and the invitation to join the waitlist goes in the caption.
- Doula helps people spot patterns and protect recovery time. Never say it prevents, diagnoses or treats anything.
- App screens use the app's own wording. Names, meetings, times and heart rates in them are examples.

## Credits and licences

- [Remotion](https://github.com/remotion-dev/remotion/blob/main/LICENSE.md) is free for individuals, non-profits and companies of up to three people. Larger companies need a paid licence.
- The narrator is a computer voice, [Kokoro](https://huggingface.co/hexgrad/Kokoro-82M) (Apache 2.0).
- Music and sound effects are synthesised by `audio/build_music.py`. No samples are used.
- Source Serif 4 and Inter are under the SIL Open Font License. Photos are CC0, listed in [photo credits](../../docs/photo-credits.md).
