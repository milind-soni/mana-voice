# Mana

**Say it like you mean it.** Hold **Control + Option**, speak, then release. Mana types into the focused field on your Mac. You decide when to send.

[Watch the 19.5-second film](launch/site/mana.mp4) · [Run the interactive page](launch/README.md) · [Mac guide](mac/README.md)

![Mana voice sampler with five playable keys and a dial for expression](launch/preview.png)

## What you get

| Mode | Example |
| --- | --- |
| Plain | I wanted the blue one. |
| Emphasis | I **WANTED** the blue one. |
| Kaomoji | I love this. (♡‿♡) |

These are sample outputs. The launch film's table flip is a custom illustration. Routine instructions normally stay plain, even when a word is emphasized. You can review suggestions in Recents or remove the face.

## Run the Mac prototype

Use Apple Silicon, macOS 14 or newer, Homebrew in `/opt/homebrew`, Xcode command line tools and an Apple Development signing identity. Clone into a folder you intend to keep. The development app stores that path for its worker.

```sh
git clone https://github.com/milind-soni/mana-voice.git
cd mana-voice
brew install python@3.12 llama.cpp
/opt/homebrew/opt/python@3.12/bin/python3.12 -m venv .venv
.venv/bin/python -m pip install -r requirements.txt
.venv/bin/python fetch.py
./mac/build.sh
open mac/build/Mana.app
```

The initial setup downloads about 1.6 GB of pinned models, verifies their hashes and patches the upstream Python model. Keep the virtual environment and models in place. You can rerun `fetch.py` to verify the local files. No cloud API key is needed.

1. Allow Microphone for speech and Accessibility for insertion. If you prefer to copy manually, disable automatic insertion.
2. Click a text field and hold **⌃ Control + ⌥ Option**. Release either key to transcribe. Press **Esc** to cancel. Change the shortcut in Settings if it conflicts with VoiceOver.
3. English takes can last up to 20 seconds. The widget shows audio levels while recording. Text arrives after release. If the field changes or insertion fails, recover the take from Recents.

**Without a signing identity**, complete the Python setup through `fetch.py` and run `./Start.command`. This opens the separate local microphone playground. It has no global shortcut and does not type into other apps.

## How it works

- **Speech.** Whisper Small.en and the English ProWhistress modules share the encoder output. The transcription and stress stages use separate decoder work. Words with an alphabetic subtoken stress score of at least 0.5 are capitalized.
- **Context.** Qwen3.5 0.8B runs through a private loopback llama-server with constrained mood labels. It cannot rewrite your prompt.
- **Expression.** A local MiniLM ranker compares the emphasized text with 5,000 indexed kaomojis across 12 moods. It combines similarity, examples, mood, and emphasis. Weak matches can stay plain. The Mac client rotates only closely ranked alternatives.
- **Insertion.** The app checks the frontmost app and focused editor. It uses macOS Accessibility for native fields and Unicode typing for Codex. It never presses Return to submit your prompt. Only explicit Copy changes the clipboard.

The model can miss emphasis or choose a poor face. It does not reliably infer feelings, sarcasm, or intent. The included probes exercise examples and are not a general accuracy benchmark.

## Privacy and lifecycle

After setup, the Mac dictation path runs locally. Microphone samples go to a private worker pipe and are processed in memory. Recents keeps up to 20 results in memory until cleared or quit. Optional warm microphone mode buffers 450 ms of audio. It is off by default. Mana releases model weights after five idle minutes and closes the worker after 30.

The receiving app controls what happens to inserted text. The independent `compare.py` experiment sends built-in synthetic phrases to Cerebras only if you explicitly run it and provide a key. Neither the Mac app nor the web demo calls that script.

## Development

| Directory or file | Purpose |
| --- | --- |
| [mac/](mac/) | SwiftUI menu bar app, input capture, widget, build and isolated editor tests |
| [mac_worker.py](mac_worker.py) | In-memory audio protocol and local inference worker |
| [encoder.patch](encoder.patch), [speech.py](speech.py) | Shared Whisper encoding and word stress |
| [contextual.py](contextual.py), [ranker.py](ranker.py) | Mood classification and retrieval |
| [expressions/](expressions/) | Face descriptions, curated mappings, vectors and notices |
| [launch/](launch/) | Interactive static site, film, score, source and browser tests |

See the [Mac guide](mac/README.md) for native and audio tests. Run `.venv/bin/python -B retrieval_test.py` for 39 example prompts. To check the local web API, run `.venv/bin/python -B app.py --test` and pass its loopback URL to `.venv/bin/python -B check.py` in a second terminal. Use `.venv/bin/python -B expression_index.py` to rebuild the index if you change the mappings.

## Sources and distribution

This is a source prototype. The local development build has not been notarized. Model weights, third-party source checkouts, private recordings, and signing material are excluded. Check upstream rights before distributing the model or a commercial build. The ProWhistress checkpoint did not specify a license in the retrieved metadata.

- [ProWhistress English](https://github.com/Guhujian/ProWhistress/tree/57408020005ba764a70ed03f95574bd2a3782c81/ProWhistress-en) and [stress modules](https://huggingface.co/GuHujian/ProWhistress-en-seed42/tree/5c04e3aeef87393cbc23f6b32a507f812f55b276)
- [Whisper Small.en](https://huggingface.co/openai/whisper-small.en/tree/e8727524f962ee844a7319d92be39ac1bd25655a), [Qwen3.5 0.8B Q4_K_M](https://huggingface.co/unsloth/Qwen3.5-0.8B-GGUF/blob/6ab461498e2023f6e3c1baea90a8f0fe38ab64d0/Qwen3.5-0.8B-Q4_K_M.gguf), [MiniLM-L6-v2](https://huggingface.co/sentence-transformers/all-MiniLM-L6-v2/tree/1110a243fdf4706b3f48f1d95db1a4f5529b4d41)
- [Kaomojiya collection](https://github.com/kaomojiya-collection/kaomoji-collection/tree/2ca1b394345a437bbec9e9b9445d1dd75ae3f7d4) and [MIT notice](expressions/KAOMOJIYA-LICENSE)
- [Launch music credit and production notes](launch/README.md)
