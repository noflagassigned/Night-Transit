"""Build small-file alternatives to release attachments. Never contacts GitHub."""
import argparse
import os
from pathlib import Path
import shutil
from zipfile import ZipFile

from package import (BRANCHES, DEFAULT, GIT_BUDGET, PACKAGES, PREFIX, ROOT, VERSION,
                     add, check_size, export_files, sha, verify)

URL = "https://github.com/noflagassigned/Night-Transit"
STEPS = {
    "linux": ("Steam Deck / Linux", "In Desktop Mode, extract the ZIP. Allow `NightTransit.x86_64` to run as a program. Add it to Steam, use the Gamepad layout and leave Proton off."),
    "windows": ("Windows 10 / 11", "Extract the entire ZIP. Double-click **Play Night Transit.cmd**. It checks the included runtime and extracts it locally on first launch. For manual setup, copy `NightTransit.exe` from `Runtime.zip` into the folder with **all** the .pck files, then open the EXE. The executable is unsigned."),
    "web": ("Experimental WebGL 2", "Extract all files together. Serve the folder on a local HTTP server, open index.html through that server and click for sound."),
}


def manifest(folder):
    files = sorted(p for p in folder.rglob("*") if p.is_file())
    rows = [f"{sha(p)}  {p.relative_to(folder).as_posix()}" for p in files]
    (folder / "SHA256.txt").write_text("\n".join(rows) + "\n", encoding="utf-8")


def windows_runtime(folder, exe):
    runtime = folder / "Runtime.zip"
    with ZipFile(runtime, "x") as archive:
        # Preserve the v4 runtime ZIP metadata. Identical Git blobs cost no new copy.
        add(archive, exe, (2026, 12, 14, 6, 7, 54))
    verify(runtime, {exe.name: exe})
    launcher = (ROOT / "tools/play-windows.cmd").read_text(encoding="ascii")
    launcher = launcher.replace("@ARCHIVE_SHA@", sha(runtime)).replace("@EXE_SHA@", sha(exe))
    (folder / "Play Night Transit.cmd").write_text(launcher, newline="\r\n", encoding="ascii")


def build(platform, folder, files, packages, shared):
    verify(packages / f"{PREFIX}-{platform}.zip", files)
    folder.mkdir()
    for name, src in files.items():
        if name == "NightTransit.exe":
            windows_runtime(folder, src)
            continue
        target = folder / name
        target.parent.mkdir(parents=True, exist_ok=True)
        digest = sha(src) if src.suffix == ".pck" else None
        if digest in shared:
            # Only the staging copies share inodes. No links into the source or exports.
            try:
                os.link(shared[digest], target)
                continue
            except OSError:
                pass  # Also support filesystems without hard links.
        shutil.copy(src, target)
        if digest:
            shared[digest] = target
    label, steps = STEPS[platform]
    if platform == "windows":
        steps += ("\n\nOn a Windows Steam Deck, add the extracted `NightTransit.exe` to Steam and "
                  "use the standard Gamepad layout. Press **Start** for controls and **B** to return. "
                  "You can also tap the lower-right corner.\n\n"
                  "**Parallel reading** — Run **Set up translation.cmd** once with internet access. "
                  "The optional setup verifies about 20 MB of dependencies and tests a sample sentence. "
                  "Read offline afterwards. Drag through text, or point with the left stick and hold A to "
                  "select. Release to translate. Press T or choose Parallel reading in the book menu to "
                  "read paragraph by paragraph with LB and RB. X saves in Vocabulary. B returns to the page. "
                  "See Translator/Sources.md for offline setup, credits and troubleshooting.")
    if platform != "web":
        steps += ("\n\n**Reading shelf** — Drop DRM-free EPUB novels into the **Books** folder beside the game. "
                  "Choose **Room → Books** or use the **B** key on a keyboard. A sample story is included. "
                  "While reading, click the **left stick** to switch between the cabin and the window. "
                  "Select **A → Page & window** for left or right placement, OLED black or transparent text and optional blur. "
                  "Use **A → Page width**, the **right stick** to look around, **D-pad up/down** to tune and "
                  "**Start** for game settings. **B** returns from settings to your book.")
    (folder / "README.md").write_text(f"""# Night Transit • 02:37 • {label} • Unofficial community build

[Upstream source]({URL}) · Local build {VERSION}

{steps}

**Offline dictionary** — Keep the Dictionaries folder beside the game. Point at a word with the left stick and press A, or click or tap the word. X saves the word, B closes the card. Read saved entries from the reading menu under Vocabulary. Choose Dictionary to override the book language.
Keep all 12 .pck files together. Eight music packs contain all 66 tracks.

**The Night Reader** — Close the game. Run **Set up narration.cmd** once for local Kokoro voices. In a book press **N** or choose **Read aloud** in the reading menu. **X** plays or pauses in the narrator panel. **B** returns to the page. [Voice setup and controls](Narrator/Guide.md).

**After the Rain** — Try **Seat → Weather → Heavy Rain** on Last Tram, then **After the Rain**. Choose **Picture → Test route → After the Rain** and **Benchmark** for five views. Choose **Radio → Playlist → Station** and **Station → 89.2 FM** for the twelve Night Weather recordings. Fresh installations start on Automatic weather with Overnight and shuffle on. Existing installations keep their settings.

Choose **Seat → Scenery** for **Last Tram**, **Inland Sea** or **Sleeping District**. Try **Picture → Graphics → Midnight Ultra** with **Night grade → OLED night**. For the 5.6 music choose **Radio → Playlist → Living Window** or tune to **97.8 FM** for Office Hours.

For optional iPhone reading on a trusted private network, see [Phone pairing.md](Phone%20pairing.md) in the Windows folder.
Choose **Seat → Scenery → The Long Crossing** to ride across the river. Journey includes the crossing too.
Try **Picture → Graphics → Desktop** first. **Ultra** adds reflections, wet glass and fine material details.
Under **Picture**, select **Test route → Crossing**, then **Benchmark**. Compare runs at the same cap and grade.
Press **X** to copy the results or **B** to return. Uncapped tests temporarily remove the in-game cap.
Choose **Radio → Playlist → Crossing** for the six pieces from 5.2.
Try **Seat → Scenery → Station** with **Picture → Graphics → Balanced** to see the lights moving across the wet platform and cabin. Choose **Coast** for moonlit water.
Adjust **OLED → Passing lights** and **Reflections** to taste. **Battery** simplifies the station and rain.
Copy personal EPUBs from your previous Books folder into this one.
For all 66 in random order, set **Radio → Playlist → Overnight**, then **Radio → Shuffle → On**.
Shuffle also works within one station, Late Set, Moonlight, Still Lit, Crossing or Living Window.
Choose **Seat → Observation lounge** or press **J**. Press **M** to browse the music.
See [PLAY.txt](PLAY.txt) for controls. Physical Steam Deck and Windows tests are pending.
""", encoding="utf-8")
    manifest(folder)


def late_set(folder, packages):
    """Optionally rebuild the standalone v4 music folder for private listening."""
    from late_mix import SEQUENCE
    audio = "Night-Transit-v04-Late-Set.m4a"
    folder.mkdir()
    shutil.copy(packages / audio, folder / audio)
    tracks = folder / "Individual tracks"
    tracks.mkdir()
    for i, (slug, title) in enumerate(SEQUENCE, 1):
        shutil.copyfile(ROOT / "game/media" / (slug + ".ogg"), tracks / f"{i:02d} - {title}.ogg")
    (folder / "README.md").write_text(f"""# Night Transit — The Late Set

[Open the continuous mix]({audio}).

The M4A file is a 48 minute, 32 second stereo mix with nine chapters. Listen in any compatible audio player. Chapter controls depend on the player. The individual Ogg recordings are the original game files, numbered in listening order.

Alessandro Chemello · Noflagassigned · Private listening copy
""", encoding="utf-8")
    manifest(folder)
    check_folder(folder)


def check_folder(folder):
    for path in folder.rglob("*"):
        if path.is_symlink():
            raise ValueError(f"Unexpected link {path}")
        if path.is_file():
            check_size(path, path.stat().st_size, GIT_BUDGET)


def prepare(dest, build_dir, packages):
    if dest.resolve().is_relative_to(ROOT):
        raise ValueError("Stage downloads outside the source checkout")
    files = export_files(build_dir)
    dest.mkdir(parents=True)
    shared = {}
    for platform in files:
        branch = BRANCHES[platform]
        folder = dest / f"v{VERSION}-{branch}"
        build(platform, folder, files[platform], packages, shared)
        check_folder(folder)
        print("Verified", folder, flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destination", type=Path)
    parser.add_argument("--build", type=Path, default=DEFAULT)
    parser.add_argument("--packages", type=Path, default=PACKAGES)
    parser.add_argument("--late-set", action="store_true")
    args = parser.parse_args()
    prepare(args.destination, args.build, args.packages)
    if args.late_set:
        late_set(args.destination / "v4-music", args.packages)
