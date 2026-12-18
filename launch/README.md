# Mana launch kit

[Launch film](site/mana.mp4) · [Poster](site/cover.jpg) · [English captions](site/captions.vtt)

The 19.5-second film is a 1920 × 1080 H.264 MP4 at 30 fps with a stereo AAC soundtrack. The first comparison illustrates a custom table flip. The love and stress samples use synthetic speech with precomputed outputs. The recording pill and app view come from the native fixture. The film uses motion graphics and edited timing.

## Preview

From the repository root, run `python3 -m http.server 8080 --bind 127.0.0.1 --directory launch/site` and open [the sampler](http://127.0.0.1:8080). Only the contents of **launch/site** are needed on a static web host. Keep the Kaomojiya notice with the site. The root index is a separate Python-backed speech playground.

- Press **1–5** or tap a key. Rage plays a short synth riff. The other four keys play synthetic samples.
- Click or drag the dial, use its arrow keys, or choose Plain, Emphasis or Mana. On phones, use the three screen controls.
- Press **R** to shuffle within the current mood. Explore all 5,000 faces and choose one to swap into your prompt.
- The speaker button controls sound. The sampler uses no microphone, transcription service or analytics.

## Rebuild the film

Use the project Python environment, Node, Chrome and FFmpeg with libx264. Run these commands from `launch/`.

```sh
npm install --no-save --no-package-lock playwright
mkdir -p work
curl -fL https://opengameart.org/sites/default/files/ld47.wav -o work/beat.wav
../.venv/bin/python score.py
node render.mjs --sample
node render.mjs
ffmpeg -v error -y -ss 18.35 -i site/mana.mp4 -frames:v 1 -q:v 2 site/cover.jpg
node test.cjs
```

The score script checks the music file hash, mixes the samples and effects, and generates the voice envelopes. Sample frames and site screenshots go into the ignored `work/` folder. The browser checks use an isolated local server and a temporary browser profile.

Music by **bertsz**, [Drum and bass](https://opengameart.org/content/drum-and-bass), released under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). The track was filtered, cut and mixed with sound effects and synthetic sample speech. The music license applies to the original track.
