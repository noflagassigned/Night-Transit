# Night Transit • English to Simplified Chinese

Run **Set up translation.cmd** in the extracted Windows game folder once. Use a writable folder. Setup uses portable Python to fetch about 20 MB from files.pythonhosted.org, verifies pinned SHA-256 digests before extraction and translates “The blue cup” as a check. It creates ready.txt on success. No system Python, admin access, API key, GPU or online account is needed. The game never runs the installer or sends text to a service. Copy the entire installed folder for offline use. For setup without a connection, place these two unmodified files beside setup_translation.py in Translator before running the command.

- [CTranslate2 4.6.0 for CPython 3.12 / Windows x64](https://files.pythonhosted.org/packages/ec/4c/0ecd260233290bee4b2facec4d8e755e57d8781d68f276e1248433993c9f/ctranslate2-4.6.0-cp312-cp312-win_amd64.whl) · [PyPI](https://pypi.org/project/ctranslate2/4.6.0/) · MIT, CT2.txt. The Windows wheel also contains Intel OpenMP and an NVIDIA cuDNN library. These come directly from the upstream wheel during optional setup. Translation uses the CPU.
- [SentencePiece 0.2.1 for CPython 3.12 / Windows x64](https://files.pythonhosted.org/packages/2d/81/92df5673c067148c2545b1bfe49adfd775bcc3a169a047f5a0e6575ddaca/sentencepiece-0.2.1-cp312-cp312-win_amd64.whl) · [PyPI](https://pypi.org/project/sentencepiece/0.2.1/) · Apache 2.0, SentencePiece.txt.

If setup reports an import or DLL error, check that the [Microsoft Visual C++ x64 Redistributable](https://learn.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist) is installed. Rerun setup after correcting the issue. Keep the Dictionaries folder for the Chinese font. Other game features work without completing translation setup.

## Included components

- [Argos English–Chinese 1.9](https://argos-net.com/v1/translate-en_zh-1_9.argosmodel) from the [Argos model index](https://github.com/argosopentech/argospm-index). Model and SentencePiece data used unchanged, excluding the unused Stanza files. See README.md in Translator. Based on OPUS-MT by Jörg Tiedemann and Santhosh Thottingal, “OPUS-MT — Building open translation services for the World”, EAMT 2020, Lisbon, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Argos project licence in Argos.txt.
- [OpenCC 1.1.9](https://github.com/BYVoid/OpenCC/tree/ver.1.1.9) by BYVoid and contributors. Unchanged TSCharacters.txt under Apache 2.0, OpenCC.txt. The worker uses the first Simplified equivalent per character after the model's Mandarin output. This does not perform context-sensitive conversion.
- [Python 3.12.10 embedded Windows x64](https://www.python.org/ftp/python/3.12.10/python-3.12.10-embed-amd64.zip), Python Software Foundation and contributors. Unmodified distribution files with LICENSE.txt. The interpreter is private to the game.

The translator starts a separate process for each uncached passage, using two CPU threads and below-normal priority on Windows. Only the selected text goes to a local temporary file. A normal request removes that file. A crash can leave local files behind. Translation memory contains unencrypted Chinese text indexed by a hash of the engine version, book ID, chapter and English passage. To clear it with the game closed, remove only the reading-01.json.translations folder beside the reader settings in the game's Godot user data. Saved passages are separate local text in reading-01.json.words. Remove individual entries through Vocabulary. Keep these files private.

Machine translation may mistranslate names, times, wordplay or whole sentences. Always compare with the original. English is the only source language supported for passage translation.

## Experimental advanced engine: Hy-MT3 1.8B (Windows / Linux)

Argos remains available. The optional [Tencent Hy-MT3 1.8B Q4_K_M model](https://huggingface.co/tencent/Hy-MT3-1.8B-GGUF) uses a local llama.cpp CPU worker. The model is Apache-2.0 ([license](https://huggingface.co/tencent/Hy-MT3-1.8B-GGUF/blob/main/LICENSE.txt)); llama.cpp is MIT ([license](https://github.com/ggml-org/llama.cpp/blob/master/LICENSE)). Neither weights nor runtime binaries are included in the base ZIP. Keep upstream license files if redistributing either.

1. With the game closed, run Set up Hy-MT3.cmd (Windows), or bash "Set up Hy-MT3.sh" (Linux, Python 3.11+). The setup downloads the official pinned llama.cpp b13299 CPU runtime and Tencent's 1.35 GB model, checks both SHA-256 digests, and runs a local smoke test. On Linux the runtime is an Ubuntu x64 build; compatibility with SteamOS still needs testing. Allow at least 2 GB free space. The same upstream archive and GGUF may be placed in Translator beforehand for offline setup.
2. The model file is [available directly here](https://huggingface.co/tencent/Hy-MT3-1.8B-GGUF/resolve/main/Hy-MT3-1.8B-Q4_K_M.gguf). No account is required by the game.
3. Restart the game. An installed and tested Hy-MT3 is selected automatically. Click the engine/status text in the translation panel to switch between Argos and Hy-MT3, or cycle L3 to Engine and use left/right. Choice lasts for the reading session. Existing Argos caches are preserved and advanced translations have separate cache keys. On Linux Argos still requires a separately prepared local runtime; the original packaged Argos setup is Windows-only.

The new worker uses two CPU threads, no GPU, no local server, no API key, no network after setup. It passes only a temporary prompt file to llama-completion, never text in arguments. It translates a whole selected passage (maximum 1800 characters; the paragraph reader already splits at 850), and times out after 150 seconds. Closing the reader removes the request file, signalling cancellation. A crash may leave local temporary files behind. The model can make mistakes or follow instructions embedded in a book instead of translating them; compare with the original. This first integration has not yet been tested on actual Windows or Steam Deck hardware; runtime compatibility, speed, output formatting and quality require verification before release. Web exports do not support this engine.

### Terminal output cleanup

Hy-MT3 worker strips ANSI color/control sequences and orphaned SGR suffixes before validation. The game also sanitizes newly generated text and existing cached translations on access, and cleans phone payloads. No model download or wholesale cache deletion is needed. Paragraph breaks and ordinary Unicode text remain intact.

Automatic phone translation now uses 700-character chunks, bounded retries and smaller pieces on a failed long generation. A failed page does not prevent prefetch of the next page. The phone reports the worker error rather than a generic unavailable message. Successful translations remain cached; failed jobs are not persisted.

### Invalid generation recovery

Hy-MT3 uses the publisher's default translation instruction, explicit conversation mode and disabled terminal colors. Its revised prompt has a new cache namespace; earlier successful caches remain on disk. Invalid outputs distinguish empty output, missing Chinese characters and prompt echo. Automatic phone pages retry once with Hy-MT3 before trying Argos for a failed chunk; the phone labels fallback output. Argos must be installed via Set up translation.cmd. No external inference. CI includes a separate Windows CPU test with the pinned public model and synthetic passages only.


## Windows download

Keep model.bin.01 and model.bin.02 together. Set up translation.cmd automatically joins the parts and checks the original model before installing the optional runtime. Allow another 80 MiB of free space for the restored model. The game and reader work without translation setup.
