#!/usr/bin/env bash
# Release notes for a version of this fork, as the Release workflow publishes
# them, or a draft CHANGELOG section.
#
#   tools/release-notes.sh <version> [<from-ref>]
#   tools/release-notes.sh --draft [<from-ref>]
#
# <version> is MAJOR.MINOR.PATCH or MAJOR.MINOR.PATCH-pre (1.0.1, 1.1.0-rc.1).
# The changes are CHANGELOG.md's "## [<version>]" section. A version without
# one gets the commits since <from-ref> grouped by their titles, which is also
# what --draft prints to start that section from. The cache line is the
# section's own "Cache:" line, else worked out from the files changed since
# <from-ref>.
#
# <from-ref> defaults to the previous release tag (a stable release compares
# with the previous stable one), else FIRST_BASE: the upstream commit the first
# release is compared with. "#N" and "PR #N:" in commit titles point at
# UPSTREAM's pull requests. HEAD is the release commit.
set -euo pipefail

upstream=${UPSTREAM:-larpcity/larp}
first_base=${FIRST_BASE:-5abf5e33}
cd "$(git rev-parse --show-toplevel)"

usage="usage: tools/release-notes.sh <version> [<from-ref>] | --draft [<from-ref>]"
version=
case "${1:-}" in
    --draft) shift ;;
    '' | -*) echo "$usage" >&2; exit 2 ;;
    *)
        version=${1#v}
        shift
        [[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$ ]] || { echo "not a version: $version" >&2; exit 2; }
        ;;
esac

from=${1:-}
if [ -z "$from" ]; then
    describe=(git describe --tags --abbrev=0 --match 'v[0-9]*')
    [ -n "$version" ] && describe+=(--exclude "v$version")
    [[ $version == *-* ]] || describe+=(--exclude 'v*-*')
    from=$("${describe[@]}" HEAD 2>/dev/null) || from=$first_base
fi
git rev-parse -q --verify "$from^{commit}" >/dev/null || { echo "unknown ref: $from" >&2; exit 1; }
since=$(git describe --tags --always "$from")
commits=$(git log --no-merges --reverse --format='%h%x09%s' "$from..HEAD")

# Bare "#N" in a title is an upstream pull request, not one of this repository's.
link() { sed -E "s,(^|[^[:alnum:]_/])#([0-9]+),\\1$upstream#\\2,g"; }

# Leading and trailing blank lines out, inner ones kept.
trim() { awk 'NF { for (; blank > 0; blank--) print ""; print; seen = 1; next } seen { blank++ }'; }

# NONE, PARTIAL or FULL, by the rules in docs/releases.md (conservative: when
# unsure, FULL).
cache_level() {
    local files rest
    files=$(git diff --name-only "$from" HEAD -- \
        crates/larp-shader/src shaders \
        crates/larp-gpu/src/shader_cache.rs crates/larp-gpu/src/shader_replace.rs \
        crates/larp-gpu/src/pipeline.rs crates/larp-gpu/src/pipeline \
        crates/larp-gpu/src/descriptor.rs crates/larp-gpu/src/descriptor |
        grep -vE '^crates/larp-shader/src/emit/(buffer_tests|host|validator)\.rs$' || true)
    rest=$(printf '%s\n' "$files" |
        grep -vE '^(crates/larp-shader/src/emit/by_hash/|crates/larp-shader/src/emit/(sites/table|rect)\.rs$|shaders/replace/|crates/larp-gpu/src/(shader_replace|pipeline|descriptor)\.rs$|crates/larp-gpu/src/(pipeline|descriptor)/)' || true)
    if [ -z "$files" ]; then echo NONE; elif [ -n "$rest" ]; then echo FULL; else echo PARTIAL; fi
}

cache_auto() {
    case $(cache_level) in
        NONE) echo "**Cache: NONE** — a drop-in update: no shader or pipeline recompile." ;;
        PARTIAL) echo "**Cache: PARTIAL** — only the affected shaders and pipelines rebuild on the first start." ;;
        FULL) echo "**Cache: FULL** — the first start recompiles the shaders. Keep your \`cache\\\` folder: it is invalidated automatically." ;;
    esac | sed "s/\$/ (Worked out from the files changed since $since.)/"
}

# The commits grouped by their titles: LarpCity PRs (one line per PR), then by
# conventional type.
draft() {
    [ -n "$commits" ] || { echo "No changes since $since."; return; }
    printf '%s\n' "$commits" | awk -F'\t' -v up="$upstream" '
        function add(group, line) { body[group] = body[group] "- " line "\n" }
        $2 ~ /^PR #[0-9]+: / {
            match($2, /^PR #[0-9]+: /)
            n = substr($2, 5, RLENGTH - 6)
            if (!(n in title)) { order[++np] = n; title[n] = substr($2, RLENGTH + 1) }
            picked[n]++
            next
        }
        $2 ~ /^Revert "/ { add("Reverted", $2); next }
        $2 ~ /^(fork:|(ci|docs|chore|build|test|style|refactor)(\([^)]*\))?!?:)/ { add("Fork, CI and docs", $2); next }
        $2 ~ /^perf(\([^)]*\))?!?:/ { add("Performance", $2); next }
        $2 ~ /^fix(\([^)]*\))?!?:/ { add("Fixes", $2); next }
        $2 ~ /^(feat|port)(\([^)]*\))?!?:/ || $2 ~ /^Add / { add("Added", $2); next }
        NF > 1 { add("Other", $2) }
        END {
            if (np) {
                print "### Ported pull requests"
                for (i = 1; i <= np; i++) {
                    n = order[i]
                    printf "- %s#%s: %s%s\n", up, n, title[n], (picked[n] > 1 ? " (" picked[n] " commits)" : "")
                }
                print ""
            }
            split("Added|Fixes|Performance|Reverted|Fork, CI and docs|Other", groups, "|")
            for (i = 1; i in groups; i++)
                if (groups[i] in body) printf "### %s\n%s\n", groups[i], body[groups[i]]
        }' | link | trim
}

if [ -z "$version" ]; then
    echo "Cache: $(cache_level) (worked out from the files changed since $since; check it)"
    echo
    draft
    exit 0
fi

section=
if [ -f CHANGELOG.md ]; then
    section=$(awk -v v="$version" '
        /^## \[/ { if (on) exit; on = index($0, "## [" v "]") == 1; next }
        on' CHANGELOG.md | trim)
fi

if [ -n "$section" ]; then
    cache=$(printf '%s\n' "$section" | grep -m1 '^Cache:' | sed -E 's/^Cache:[[:space:]]*/**Cache:** /' || true)
    [ -n "$cache" ] || cache=$(cache_auto)
    body=$(printf '%s\n' "$section" | grep -v '^Cache:' | cat -s | trim)
else
    echo "CHANGELOG.md has no [$version] section: grouping the commits instead." >&2
    cache=$(cache_auto)
    body=$(draft)
fi

count=$(printf '%s' "$commits" | grep -c . || true)
printf '%s\n\n%s\n\n' "$cache" "$body"
printf '<details><summary>All %s commits since %s</summary>\n\n' "$count" "$since"
printf '%s\n' "$commits" | awk -F'\t' 'NF > 1 { printf "- `%s` %s\n", $1, $2 }' | link
printf '\n</details>\n'
