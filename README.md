# The House in Fata Morgana on Android

Play your copy of the PC (Steam) release of *The House in Fata Morgana* on an Android phone.

**This repo does not contain the game.** You need your own copy. It's on
[Steam](https://store.steampowered.com/app/303310/). Novectacle is a small studio, so please support them.
This repo holds only the small startup patch that lets the PC game data run in a KiriKiri player app
on Android.

## How it works

The PC release runs on the KiriKiri2 engine, and its data archives aren't encrypted, so
Android KiriKiri players (Kirikiroid2, krkr2) can read them directly. The game files are used
exactly as shipped; nothing is extracted or converted.

What would otherwise stop the game is the set of Windows-only plugins its scripts load (Steam
achievements, multi-monitor positioning, font loading). `game-folder/data.xp3` is a 6 KB
startup archive that runs first. It:

- lets the game skip any plugin that doesn't exist on Android, and fills in what's missing
- keeps save files in a `savedata/` folder inside the game folder
- reads the language from `language.txt` (the PC build asks Steam)
- shows the game's yes/no questions (overwrite save, load, return to title) as native Android
  dialogs. The PC version opens them in a second window, which freezes the game on Android.
- then starts the game's own, unmodified scripts

The source is [`src/startup.tjs`](src/startup.tjs).

## Setup

### 1. Build the game folder (on your PC)

1. Download this repo (green **Code** button → **Download ZIP**) and unzip it.
2. From your installed game folder (Steam → right-click the game → Manage → Browse local files), copy:
   - `data.xp3` → into `game-folder/`, then **rename it to `fata_main.xp3`**
   - `data_en.xp3` → into `game-folder/` (or another language, see below)
   - the `fonts` folder → into `game-folder/` (optional)

   You should now have:
   ```
   game-folder/
     data.xp3        (from this repo — the startup patch)
     fata_main.xp3   (your game's data.xp3, renamed)
     data_en.xp3     (from your game)
     language.txt
     fonts/          (optional)
   ```
3. Copy `game-folder` to your phone, for example to `Internal storage/Games/FataMorgana/`.

### 2. Install a KiriKiri player app

| App | Notes |
|---|---|
| [krkr2](https://github.com/2468785842/krkr2/releases) | Take the **`-all.apk`** (or `-armeabi-v7a.apk` on 32-bit phones), not the arm64-only one. Needs Android 10+. Allow "All files access". |
| [Kirikiroid2](https://github.com/zeas2/Kirikiroid2/releases) 1.3.9 | The classic player. **On Android 14+ the official APK won't install** ("not compatible"), because it targets Android 3.0. Patch it first (below). |
| [Kirikiroid2Yuri](https://github.com/YuriSizuku/Kirikiroid2Yuri/releases) | A community enhancement of Kirikiroid2. On Android 14+ it needs the same patch. |

#### Patching Kirikiroid2 for Android 14+ (Windows)

[`tools/patch-apk-sdk.ps1`](tools/patch-apk-sdk.ps1) raises the APK's API level from 11 to 23
(Android 6.0), the minimum Android 14+ will install, and re-signs it with a key made on your PC.
It changes nothing else.

```powershell
winget install Microsoft.OpenJDK.17
powershell -ExecutionPolicy Bypass -File tools\patch-apk-sdk.ps1 -In Kirikiroid2_1.3.9.apk -Out Kirikiroid2_android14.apk
```

After installing the patched app, grant storage access yourself (the old app never asks):
**Settings → Apps → the KiriKiri app → Permissions → Files and media → Allow.** If Android warns it
"was built for an older version", tap OK.

### 3. Play

Open the player app, browse to the game folder, and tap `data.xp3`.

If the text uses a plain system font, set the app's default font to `fonts/DroidSerif.ttf` (the font the
game uses for dialogue).

## Other languages

Copy the matching `data_XX.xp3` from your game and write its code in `language.txt`:
`en`, `jp`, `fr`, `it`, `ko`, `pt-br`, `ru`, `zh`. For Japanese, Korean and Chinese, also copy the
matching CJK font from the game's `fonts` folder and pick it as the app's default font.

## Troubleshooting

- Messages starting with `[android] plugin not available, skipped` are expected and harmless.
- Any other script error: please open an issue with the message, your phone model and Android version.

## Rebuilding `data.xp3`

Only needed if you change `src/startup.tjs`:

```powershell
$t = [IO.File]::ReadAllText("$PWD\src\startup.tjs")
[IO.File]::WriteAllText("$PWD\src\startup.utf16.tjs", $t, (New-Object Text.UnicodeEncoding($false,$true)))
.\tools\pack-xp3.ps1 -Out game-folder\data.xp3 -Files @{ 'startup.tjs' = "$PWD\src\startup.utf16.tjs" }
```

## Legal

*The House in Fata Morgana* © Novectacle; English release by MangaGamer. This is an unofficial fan
project, not affiliated with or endorsed by them. No game files are distributed here. Please don't
open issues or pull requests that contain game data or links to it.

The patch and tools in this repo are released under the [MIT License](LICENSE). The game is not.
