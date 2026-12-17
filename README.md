<div align="center">

# Night Transit — 02:37

**The Archive State Edition** · Alessandro Chemello · Noflagassigned

### [Download for Windows · 5.9 · Free · 375 MiB](https://github.com/noflagassigned/Night-Transit/archive/refs/tags/v5.9.zip)

[Build or contribute](CONTRIBUTING.md) · [Release notes](https://github.com/noflagassigned/Night-Transit/releases/tag/v5.9) · [Installation](#installation) · [The books](#the-books)

<img src="screens/last-tram.png" width="900" alt="An amber reading lamp, a cup and a radio beside a rainy train window. A yellow tram passes across the water.">

*Your ticket has already been paid for.*<br>
*Your destination is optional.*<br>
*You are not required to arrive.*

</div>

It's 02:37. By the time you reach the bottom of the page, the town outside your window has given way to water.

Night Transit is a quiet, first-person night train journey through the Archive State. Walk to the observation lounge, settle into your sleeper or let the train run while you listen. The route repeats for as long as you stay. There are no objectives or deadlines.

## Installation

1. [Download Night-Transit-5.9.zip](https://github.com/noflagassigned/Night-Transit/archive/refs/tags/v5.9.zip). GitHub’s green Code button downloads the source project.
2. Extract the whole ZIP to a new writable folder. Open the extracted **Night-Transit-5.9** folder and double-click **Play Night Transit.cmd**. This unsigned Windows build checks and unpacks the included engine on first launch.
3. Start with the volume low. Press **Esc** or **Start** for settings. Choose **Room → Books** for the shelf or **Radio → Music library** to pick a recording.

Windows 10 or 11, 64-bit, with OpenGL 3.3. Keyboard and mouse or gamepad. English interface. The train, books, music and dictionaries work offline without an account.

<details>
<summary>Manual start, Windows Steam Deck and existing installations</summary>

Copy **NightTransit.exe** from **Runtime.zip** beside **NightTransit.pck** and open the EXE. Keep all twelve .pck files together. **PLAY.txt** contains the complete control guide.

On a Steam Deck running Windows, add the extracted EXE to Steam and use the standard Gamepad layout. Try **Picture → Night grade → OLED night** and **Graphics → Balanced**.

Moving from an earlier build? Keep a backup. Install the new version separately and copy personal EPUBs into its **Books** folder. Reading positions and bookmarks are stored in your local user profile.

</details>

## The books

![Five Archive State titles on the in-game shelf](screens/library.png)

Four novels by Alessandro Chemello in English, plus a Spanish edition of the first. All five complete EPUBs are in the **Books** folder. Read them aboard the train or open them in a separate EPUB reader.

- *The Joke With No Author*
- *The Neojungle Has Filed a Complaint*
- *Please Vacate Before Your Birthdate*
- *Your Thoughts Have Been Returned to Specification*
- *El chiste sin autor* · edición en español

Bring your own reflowable, DRM-free EPUBs by dropping them into **Books**. Switch shelves with left and right. Aboard the train, press **B** on the keyboard to open the shelf. Choose a title with **A** or **Enter**. **LB / RB** or the arrow keys turn pages. **X** marks your place.

| The reading lamp | The inland sea |
| --- | --- |
| ![Reading the included sample story, with a highlighted sentence](screens/reading.png) | ![The train passing a ferry beneath a mountain range](screens/inland-sea.png) |

Use **Page & window** to put the text on either side of the screen, give it a black background or let the rain show through. Click a word or point with the left stick and press **A** to look it up.

Enhanced read-aloud voices and English-to-Simplified-Chinese translation need separate downloads for setup. Leave the two model parts together. Translation setup joins and checks them automatically. Speech and translation run locally and may make mistakes. See **Narrator/Guide.md** and **Translator/Sources.md**. Optional phone sharing uses unencrypted local traffic. Read **Phone pairing.md** first and use it only on trusted private Wi-Fi.

## On the air

Five stations, 66 original recordings and almost six hours of instrumental music. Press **M** to browse the catalogue or leave shuffle on. Turn the receiver down for the sound of the wheels. You can dim the lamp, close the curtains or let a sleep timer fade the sound.

![Music library showing all five stations](screens/radio.png)

---

**Windows beta** · Created by Alessandro Chemello / Noflagassigned using AI-assisted development, algorithmic composition and synthesis. The books are provided for personal reading. See [credits and rights](CREDITS.txt) and the accompanying third-party notices.

## Fork the game

[**Contributor guide**](CONTRIBUTING.md) · [Report a bug](https://github.com/noflagassigned/Night-Transit/issues) · [Architecture and artwork](project/DESIGN.md)

Fork **main**, import **game/project.godot** in Godot 4.7.2 standard and press **F5**. The project includes the original game code, shaders, media, asset generators, sample story, tests and packaging tools. The five novels are in the official Windows download only.

| Material | What you can do |
| --- | --- |
| Original code | [MPL 2.0](LICENSE). Use it commercially or privately. When distributing modified covered files, provide their corresponding source under the MPL. |
| Original game assets | [Noncommercial community builds with credit](ASSETS.md). Mark forks as unofficial. |
| Novels, covers, Archive State lore and branding | Reserved. The official book download is for personal reading. Exclude the novels from distributed forks. |
| Third-party components | [Separate license notices](NOTICE.md) apply. |
