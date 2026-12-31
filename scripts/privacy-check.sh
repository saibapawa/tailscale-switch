#!/bin/bash
# Looks for personal details that secret scanners miss: home folder paths, drive paths,
# email addresses, and any words listed in .privacy-words. It reads binary files too
# (strings), and unpacks zstd files such as Blender's .blend first.
#
#   scripts/privacy-check.sh            every tracked file
#   scripts/privacy-check.sh --staged   what is about to be committed
#   scripts/privacy-check.sh --history  every version of every file in the current branch's history
#
# Extra words: one per line in .privacy-words (git-ignored, never committed), or in the
# PRIVACY_WORDS environment variable (one per line), for example from a CI secret.
# Exits 1 and lists each hit when anything is found.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

mode=${1:-all}
case $mode in all|--staged|--history) ;; *) echo "usage: $0 [--staged|--history]" >&2; exit 2;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# Patterns are extended regular expressions, matched without case.
patterns=$work/patterns
{
    echo '/Users/[A-Za-z0-9._-]+'
    echo '/Volumes/[A-Za-z0-9]'
    echo '/home/[A-Za-z0-9._-]+/'
    echo 'C:\\\\Users\\\\'
    echo '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[A-Za-z0-9.-]*[A-Za-z]{2,}'
} > "$patterns"
words=$work/words
{
    if [[ -f .privacy-words ]]; then cat .privacy-words; fi
    if [[ -n ${PRIVACY_WORDS:-} ]]; then printf '%s\n' "$PRIVACY_WORDS"; fi
} | sed -e 's/#.*//' -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' | grep -v '^$' > "$words" || true

# Addresses that are fine to publish.
allowed='noreply\.github\.com|noreply@anthropic\.com|@example\.(com|org)|@users\.noreply'

# Writes one file's readable text to $work/text, and sets is_media=1 for binary files
# that are not zstd archives (images, video, sound), where random bytes can look like
# short words or addresses.
text_of() {
    local f=$1
    is_media=0
    if [[ $(head -c 4 "$f" | xxd -p) == 28b52ffd ]]; then
        zstd -dcq "$f" 2>/dev/null | strings -a -n 4 > "$work/text" || true
    elif grep -qI . "$f" 2>/dev/null || [[ ! -s $f ]]; then
        cat "$f" > "$work/text"
    else
        strings -a -n 4 "$f" > "$work/text"
        is_media=1
    fi
}

# In media, a real address has a known ending, and a listed word must be 5+ letters.
media_email='[a-z0-9._%+-]+@[a-z0-9-]+(\.[a-z0-9-]+)*\.(com|net|org|io|dev|me|co|app|edu|gov)\b'

# On CI, logs are public, so a listed word is reported without being shown.
redact_words() {
    if [[ -n ${CI:-} ]]; then sed -E 's/^([0-9]+):.*/\1:[a listed private word]/'; else cat; fi
}

hits=$work/hits
: > "$hits"
check() { # $1 = label, $2 = file holding the content
    local t=$work/text pats=$patterns wl=$words
    text_of "$2"
    if [[ $is_media == 1 ]]; then
        pats=$work/media_patterns wl=$work/media_words
        { grep -v '@' "$patterns"; echo "$media_email"; } > "$pats"
        awk 'length($0) >= 5' "$words" > "$wl"
    fi
    { grep -n -o -i -E -f "$pats" "$t" | grep -v -i -E "$allowed" || true
      if [[ -s $wl ]]; then grep -n -o -i -w -F -f "$wl" "$t" | redact_words || true; fi
    } | sort -u | sed "s|^|$1:|" >> "$hits"
}

blob=$work/blob
case $mode in
    all)
        while IFS= read -r -d '' f; do
            [[ -f $f ]] && check "$f" "$f"
        done < <(git ls-files -z)
        ;;
    --staged)
        while IFS= read -r -d '' f; do
            git show ":$f" > "$blob" 2>/dev/null && check "$f" "$blob"
        done < <(git diff --cached --name-only -z --diff-filter=ACMR)
        ;;
    --history)
        git rev-list --objects HEAD | while read -r sha path; do
            [[ -n ${path:-} && $(git cat-file -t "$sha") == blob ]] || continue
            git cat-file blob "$sha" > "$blob"
            check "$path@${sha:0:7}" "$blob"
        done
        git log HEAD --format='%an <%ae>%n%cn <%ce>%n%B' > "$blob"
        check "commit messages and authors" "$blob"
        ;;
esac

if [[ -s $hits ]]; then
    echo "privacy-check: personal details found (file:line:match):" >&2
    sort -u "$hits" >&2
    echo "Remove them, or if a hit is fine to publish, add it to the allowed list in scripts/privacy-check.sh." >&2
    exit 1
fi
echo "privacy-check: clean ($mode)"
