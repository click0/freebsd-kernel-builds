#!/bin/sh
# Make a GitHub release whose notes link to the archives of the latest official
# FreeBSD snapshot of a stable branch (amd64). Nothing is copied.
#
#   scripts/snapshot-links.sh [-dn] [-R owner/repo] branch
#   scripts/snapshot-links.sh stable/15
#
#   -n   dry run: show the notes, do not touch GitHub
#   -d   leave the release a draft
#   -R   repository for the release (default: click0/freebsd-builds-<N>-stable)
#
# FreeBSD replaces the files of a snapshot with each new one, under the same
# address. So the notes also keep the src commit, sizes and SHA-256 sums: if a sum
# differs, the link already leads to a newer snapshot.
#
# Needs curl and gh (logged in, or GH_TOKEN with "Contents: read and write").

set -eu

BASE=${BASE:-https://download.freebsd.org/snapshots/amd64}

die() { echo "snapshot-links: $*" >&2; exit 1; }
usage() { sed -n '2,/^$/s/^# \{0,1\}//p' "$0"; }
get() { curl -fsSL --retry 5 "$@"; }

dry='' draft=false repo=''
while getopts dnR:h opt; do
	case $opt in
	d) draft=true ;;
	n) dry=1 ;;
	R) repo=$OPTARG ;;
	h) usage; exit 0 ;;
	*) usage >&2; exit 2 ;;
	esac
done
shift $((OPTIND - 1))
[ $# -eq 1 ] || { usage >&2; exit 2; }
branch=$1
major=${branch#stable/}
case $branch/$major in stable/*/[1-9][0-9]) ;; *) die "need a branch like stable/15: $branch" ;; esac
[ -n "$repo" ] || repo=click0/freebsd-builds-$major-stable

tmp=$(mktemp -d "${TMPDIR:-/tmp}/snapshot.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
trap 'exit 1' HUP INT TERM

# the folder is renamed with each minor version: 15.2-STABLE, then 15.3-STABLE
get "$BASE/" > "$tmp/index" || die "cannot read $BASE/"
version=$(grep -o "$major\.[0-9]*-STABLE" "$tmp/index" | sort -t . -k 2n | tail -n 1)
[ -n "$version" ] || die "no $branch snapshot in $BASE/"
url=$BASE/$version

revision=$(get "$url/REVISION") || die "cannot read $url/REVISION"
date=$(get "$url/BUILDDATE") || die "cannot read $url/BUILDDATE"
built=$(get "$url/GITBRANCH") || die "cannot read $url/GITBRANCH"
case $revision in ''|*[!0-9a-f]*) die "bad REVISION: $revision" ;; esac
case $date in ''|*[!0-9]*) die "bad BUILDDATE: $date" ;; esac
[ "$built" = "$branch" ] || die "$url is built from $built, not from $branch"
get "$url/MANIFEST" | cut -f 1,2 > "$tmp/manifest"
grep -q '^kernel\.txz' "$tmp/manifest" || die "kernel.txz is not in MANIFEST"

tag=snapshot-$date-$revision
{
	echo "Official FreeBSD \`$version\` snapshot of $date, amd64. The links lead to"
	echo "download.freebsd.org, this release holds no archives of its own."
	echo
	echo "- src: https://github.com/freebsd/freebsd-src/commit/$revision"
	echo "- folder for installers: $url"
	echo
	echo '| File | Bytes | SHA-256 |'
	echo '|---|---:|---|'
	while read -r name sum; do
		case $name in ''|*[!A-Za-z0-9._-]*) die "bad name in MANIFEST: $name" ;; esac
		case $sum in *[!0-9a-f]*) die "bad SHA-256 of $name in MANIFEST" ;; esac
		[ ${#sum} -eq 64 ] || die "bad SHA-256 of $name in MANIFEST"
		size=$(get -I "$url/$name" | tr -d '\r' |
			awk 'tolower($1) == "content-length:" { n = $2 } END { print n }')
		[ -n "$size" ] || die "$url/$name does not open"
		echo "| [$name]($url/$name) | $size | \`$sum\` |"
	done < "$tmp/manifest"
	echo
	echo "[MANIFEST]($url/MANIFEST)"
	echo
	echo "**The links are not permanent.** FreeBSD puts each new snapshot at the same"
	echo "address. If the SHA-256 of a file differs from this table, it is from a newer one."
} > "$tmp/notes"
# the snapshot could have been replaced while we were reading it
[ "$(get "$url/REVISION")" = "$revision" ] || die "the snapshot has just changed, run again"

echo "Release $tag in $repo:"
cat "$tmp/notes"
if [ -n "$dry" ]; then
	echo 'Dry run, nothing was published.'
	exit 0
fi

gh api --paginate "repos/$repo/releases?per_page=100" --jq '.[].tag_name' > "$tmp/tags" ||
	die "cannot read the releases of $repo"
! grep -Fqx "$tag" "$tmp/tags" || die "$tag already exists in $repo"
# never "Latest": that mark stays on a release with archives
gh api "repos/$repo/releases" -f tag_name="$tag" -F draft=$draft -f make_latest=false \
	-f name="$version snapshot $date" -F body=@"$tmp/notes" --jq '"Done: " + .html_url' ||
	die "cannot create a release in $repo"
