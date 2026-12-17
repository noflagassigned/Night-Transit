# The Night Reader · 5.9

## Listen locally on Windows

1. Close Night Transit. Run **Set up narration.cmd** next to **NightTransit.pck**. Allow about 150 MB for downloads and at least 600 MB of free space for staging. Setup uses the included Windows x64 Python 3.12 in Translator. You do not need to set up translation to listen to the original book.
2. Open **Room → Books**, choose an EPUB and press **N** or choose **Read aloud** from the reading menu. With the left-stick cursor hidden, press **A**, then **Up** twice, then **A**. Choose **Play**. Press **B** to follow along. A little preparation time before the first sentence is normal.
3. In Read aloud, **X** plays or pauses, **LB / RB** step between sentences, and **Left / Right** change the selected control. Enter or A activates a row. Choose **From this page** to replace the listening position. To start at a particular sentence, open a word definition and click **L3** or tap **Read here**. **Y** on the definition pronounces just that word.
4. **Listen by the window** hides the book. Tap or press B to return. **Bedtime** uses the game's black-screen sleep mode. Left and right on that row select a timer, A starts it. The audio fades in the final 45 seconds. Leave Windows awake. The game cannot play while the computer is suspended. Press a button to return. **Stop after → Chapter** stops at a chapter boundary. The saved position is the last sentence started, so resuming can repeat it.
5. The language defaults to the EPUB tag, falling back to English. Choose English, Spanish or Mandarin for a manual override. Set Voice, Mandarin voice, Speed, Volume and Highlight per book. Voice preview uses a sample phrase. The **Windows** engine tries a matching installed System.Speech desktop voice via Windows PowerShell. It requires local script execution to be allowed. It may be unavailable on some systems. No change to the system execution policy is necessary to use Kokoro.

## Translation and selected passages

**English → Mandarin** reads local translations. **English + Mandarin** plays each English phrase followed by its translation. These two choices require the existing English-to-Chinese translator. Run **Set up translation.cmd** once for the smaller CPU model. An installed Hy-MT3 takes priority. The extra work can cause pauses on a handheld. Translation and pronunciation of names, numbers and literary phrases can be imperfect.

In a selected passage or Parallel reading, press N or tap Listen for the original, or tap Mandarin for the translated passage once ready. Close the panel to stop the sample. In dictionary cards use Y or Listen. Opening a translation or definition pauses the main narration. Choosing a sample stops the current narration and keeps the sentence for later resume.

## Privacy and troubleshooting

- The game does not download voices on launch. Setup uses pinned files from PyPI and GitHub, checks SHA-256 before extraction and tests a synthetic phrase. It does not open your books. An offline installer can use the three original archives placed in Narrator with the exact filenames in setup.py. Keep Narrator and Translator beside the game. Never mix individual DLLs from other releases. Use a short local installation path if the engine cannot find files.
- Playback runs locally. The worker handles one short phrase at a time through a temporary folder under the Godot user profile. Audio is buffered in memory. A crash can leave a request or WAV in a speech-* folder. With the game closed those folders can be removed. No permanent audiobook is created. Character offsets and preferences are in reading-01.json. Translated text uses the existing local translation cache. The separate phone sharing feature retains its own opt-in rules.
- If speech fails, check the selected engine, Windows x64 Visual C++ runtime, available storage and the setup test. Keep the game closed while re-running setup. Do not disable system security features. Keep previous versions and a profile backup if you intend to downgrade.

## Optional downloads and licences

- [Kokoro 82M](https://huggingface.co/hexgrad/Kokoro-82M) and [sherpa-onnx multilingual INT8 v1.0](https://github.com/k2-fsa/sherpa-onnx/releases/tag/tts-models). The archive contains the model, voice table, pronunciation lexicons, eSpeak data, README and Apache 2.0 model licence.
- [sherpa-onnx 1.13.8](https://pypi.org/project/sherpa-onnx/1.13.8/) and [core](https://pypi.org/project/sherpa-onnx-core/1.13.8/). The selected version supports the included pronunciation backend. Setup keeps wheel metadata. Dependencies include ONNX Runtime and eSpeak NG. Model and dependency downloads are separate from the game distribution. Separate terms apply to voice data and runtime components, including GPL components. No voice cloning or online speech API.
