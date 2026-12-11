# Changelog

Each release of this fork, newest first. Versions are this fork's own [SemVer](https://semver.org) line, not LarpCity's numbers (see [Versioning](README.md#versioning)). Each entry starts with what updating does to your shader cache.

Before tagging a release, add its section here: `bash tools/release-notes.sh --draft` prints a draft from the commits since the last release. The Release workflow publishes the section as the release notes.

## [Unreleased]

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
