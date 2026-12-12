# Changelog

Each release of this fork, newest first. Versions are this fork's own [SemVer](https://semver.org) line, not LarpCity's numbers (see [Versioning](README.md#versioning)). Each entry starts with what updating does to your shader cache.

Before tagging a release, add its section here: `bash tools/release-notes.sh --draft` prints a draft from the commits since the last release. The Release workflow publishes the section as the release notes.

## [Unreleased]

## [1.1.0-rc.2] - 2026-12-12

Pre-release for testing: 1.1.0-rc.1 plus a fix for flickering hair. Extract it over a larp v1.3.0 `Larp\` folder, or over Mimesis 1.0.0 or 1.1.0-rc.1.

Cache: NONE. No shader or pipeline changes: updating from Mimesis 1.0.0 or 1.1.0-rc.1 keeps your compiled shaders.

### Fidelity
- Hair, wigs and beards no longer flash another hair's colour for a frame (most visible at a 30 fps cap, and on the wig in the mission where you put it on). The two small textures that hold the colours of the hair on screen are now copied when the game records the copy, not later when the list is submitted, by which time the game could have written the next frame's rows there. Every other copy is unchanged. On by default; `LARP_HAIR_TABLES=0` turns it off, and so does profile [2] Safe. From the patch pedrovl97-netizen posted on LarpCity [#3450](https://github.com/larpcity/larp/issues/3450) (not a pull request upstream). Its author measured the flicker going from 15-59 a minute to none, on NVIDIA; not yet tested on AMD.

If your hair or the wig still flickers (or now looks wrong), say so in an issue with your GPU, driver, frame rate cap and the profile you picked.

## [1.1.0-rc.1] - 2026-12-12

Pre-release for testing: Mimesis 1.0.0 plus rain from the weather calendar, on by default. Extract it over a larp v1.3.0 `Larp\` folder, or over Mimesis 1.0.0.

Cache: NONE. No shader or pipeline changes: updating from Mimesis 1.0.0 keeps your compiled shaders.

### Fidelity
- Rain from the weather calendar: its rain types (drizzle, shower and the like) rain in free roam instead of drawing a dry sky with almost no rain. Two switches, both on here and off upstream: `LARP_WEATHER_RAIN_SKY=1` gives those types the sky of their base type, and `LARP_WEATHER_RAIN_LINEAR=1` sends light rain's coverage as `K^0.5` (`LARP_WEATHER_RAIN_LINEAR_EXP` sets the exponent). `=0` turns either off, and profile [2] Safe turns both off. Game build 1.0.2.1 only. LarpCity [#5618](https://github.com/larpcity/larp/pull/5618), still a draft upstream: its author tested it on AMD under Linux/Proton, not yet on Windows. Rain streaks in the air can still look faint next to the rain's sound and splashes.
- The rain sky runs next to `LARP_WEATHER_FIX`: it is placed before the weather fix's own hook, so both are active.

If it rains for you (or does not), say so in an issue with your GPU, driver and the profile you picked: that decides whether it stays on for 1.1.0.

## [1.0.0] - 2026-12-11

First release on this fork's own version line: [RedLarp](https://github.com/snakeed/RedLarp) `v1.3.0-amd-redlarp.2` plus the changes below. Extract it over a larp v1.3.0 `Larp\` folder.

Cache: FULL compared with larp v1.3.0 and RedLarp v1.3.0-amd-redlarp.2. The makeup fix changes 221 pixel shaders, so the first start recompiles them. Keep your `cache\` folder.

### Fidelity
- Mirror makeup (Everyday, Evening): no more glossy, plastic-looking or dark-brown faces. LarpCity [#3260](https://github.com/larpcity/larp/pull/3260), [#3261](https://github.com/larpcity/larp/pull/3261).
- Dynamic weather progression and season fixes, on by default (`LARP_WEATHER_FIX=0` turns them off). From [sov87/larp-weather-fix](https://github.com/sov87/larp-weather-fix).

### Performance
- Less stutter when aiming, and in the phone, binoculars and inspect views. LarpCity [#5399](https://github.com/larpcity/larp/pull/5399), [#4910](https://github.com/larpcity/larp/pull/4910), [#4404](https://github.com/larpcity/larp/pull/4404), [#5400](https://github.com/larpcity/larp/pull/5400). The last three are still open upstream.
- `LARP_INFLATE=libdeflate` (DirectStorage inflate) and `LARP_ARENA_KEEP=256` (pager arena pages kept committed), from [dasidk/bandaid](https://github.com/dasidk/bandaid). They are on in `mimesis.cmd` and off in profile [2] Safe.

### Stability
- Atmospheric fog tile worklists stay within the visible grid. LarpCity [#2998](https://github.com/larpcity/larp/pull/2998).

### Packaging
- Releases are built and published by CI: an UPDATE zip, its SHA-256 sums and these notes. The window title shows `LarpCity mimesis-v1.0.0-amd`.
- The fork is named Mimesis. Its launcher is `mimesis.cmd` (RedLarp's `redlarp.cmd`, renamed), and it keeps your last profile choice.
