# Contributing to Night Transit

Thank you for helping keep the train running. Small fixes to the reader, controller input, audio, accessibility and rendering are welcome. Discuss large changes in [Issues](https://github.com/noflagassigned/Night-Transit/issues) before committing to them.

## Run the game

1. Fork [Night-Transit](https://github.com/noflagassigned/Night-Transit) on GitHub. Keep **Copy the main branch only** selected. Clone your fork. The release tag and Windows branch are built downloads and contain separate books.
2. Install [Godot 4.7.2 standard](https://godotengine.org/download/archive/4.7.2-stable/). Import **game/project.godot** in the project manager. Wait for asset import and press **F5**. The first import may take several minutes.
3. Press **Esc** or **Start** to open settings. Experiment with the train and radio. The desktop editor uses a local user-data Books folder. Open the shelf with **B** on the keyboard, then import **project/sample/The Light Above the Bakery.epub**. No novels or private repository access are required.

[PLAY.txt](PLAY.txt) covers the controls. See [design and generators](project/DESIGN.md) for an overview. Use the Compatibility renderer. Only the full release includes the language databases, portable Windows runtime and five novel editions. The default source build uses a separate sample story.

## What goes where

| Path | Purpose |
| --- | --- |
| game/night.gd, game/panel.gd | Main scene, controller input and settings |
| game/world | Train, scenery, weather, geometry and shaders |
| game/sound.gd, game/shuffle.gd, game/media | Audio, catalogue and recordings |
| game/reading | EPUB loading, layout, dictionary, narration and translation |
| game/phone_pair.gd | Optional local companion |
| tests, tools | Regression tests, generators, worker scripts and packaging |

## Test a change

On Linux, use Bash with Godot on PATH, Python 3.11 or newer and Node.js. Run these commands from the repository root. Import before the EPUB fixtures so the fonts are available.

```sh
bash tools/check_source.sh
```

To work on a single feature after importing, run its suite directly. For example, use `godot --headless --path game --script "$PWD/tests/menu_events.gd"` or `python3 tests/books.py`. Some additional tests need optional data, models or a display. Never run the screenshot suite with personal books. For a graphics change include a comparison at 1280 × 800 and identify the hardware, settings and renderer. For an audio change describe the listening test. A software-rendered capture does not establish a device frame rate.

## Optional language data and Windows packaging

Install the matching Godot export templates, including Windows and Linux x86-64 release templates. The Linux packaging checks run the exported Windows data under a matching Linux engine. To make a complete local Windows package, first [download and extract the public v5.9 ZIP](https://github.com/noflagassigned/Night-Transit/archive/refs/tags/v5.9.zip) beside the checkout. The helper below reads only files in the pinned inventories. It joins the model parts and verifies SHA-256 locally. It does not run downloaded executables or import any books.

```sh
python3 tools/prepare_language_files.py ../Night-Transit-5.9 ../night-language
export NIGHT_DICTIONARIES="$(cd ../night-language/Dictionaries && pwd)"
export NIGHT_TRANSLATOR_PACK="$(cd ../night-language/Translator && pwd)"
bash tools/distribute.sh ../night-build --windows
```

Choose fresh output paths each time. See **../night-build/archives** for the direct build. The staging directory named **private** is local. The script does not publish anything. Test natively on Windows before recommending a build to others. Creator-only edition scripts require separate rights and inputs. They are outside the normal build path.

## Submit a pull request

Create a topic branch in your fork and send one focused pull request to **noflagassigned/Night-Transit → main**. Describe the problem, the change, what you tested and any remaining limitations. Explain any new dependencies and their licenses. Preserve existing book positions, favourite tracks, offline play, gentle sound levels and the player's ability to do nothing.

Use synthetic fixtures. Exclude personal EPUBs, saved passages, settings, phone links, voice packs, generated builds, access tokens and the Godot import cache. Do not submit the five published books or assets you cannot license. Submit original code under [MPL 2.0](LICENSE) and preserve existing notices. For original asset contributions, state their provenance and permission explicitly.

## Distributing a fork

Read [NOTICE.md](NOTICE.md) and [ASSETS.md](ASSETS.md). The MPL covers the software. For a community build with the original assets, give credit, identify it as unofficial, keep it noncommercial and include the notices. Provide a link to your matching covered source with the download. The five book editions are outside the community permission. Replace reserved material and use your own branding for an independent commercial project.
