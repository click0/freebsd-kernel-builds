#!/bin/sh
# Rewrite the "index" release of this repository: one page with links to all public
# releases of the per-branch repositories (freebsd-builds-15-stable, ...).
#
#   scripts/update-index.sh [-n]
#
#   -n   dry run: show the page, do not touch GitHub
#
# A branch repository that does not exist yet is left out, and appears by itself once
# it has a release. Needs gh (logged in, or GH_TOKEN with "Contents: read and write").

set -eu

OWNER=${OWNER:-click0}
repo=$OWNER/freebsd-kernel-builds
tag=index

die() { echo "update-index: $*" >&2; exit 1; }

dry=''
case ${1-} in
'') ;;
-n) dry=1 ;;
*) sed -n '2,/^$/s/^# \{0,1\}//p' "$0"; exit 2 ;;
esac

root=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d "${TMPDIR:-/tmp}/index.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
trap 'exit 1' HUP INT TERM

{
	echo "Links to all releases of the per-branch repositories. The archives are there,"
	echo "this page is updated automatically."
} > "$tmp/notes"

count=0
for branch in current $(cd "$root" && ls -rd stable/* releng/*); do
	# the same names as release_repo in publish.sh
	case $branch in
	stable/*) name=freebsd-builds-${branch#stable/}-stable ;;
	*) name=freebsd-builds-${branch#releng/} ;;
	esac
	# a release with archives links to them, one without them says so
	if ! gh api --paginate "repos/$OWNER/$name/releases?per_page=100" --jq '.[]
		| select(.draft | not)
		| (.assets | map({(.name): .browser_download_url}) | add // {}) as $files
		| [("base.txz", "kernel.txz", "lib32.txz", "MANIFEST") | select($files[.]) | "[\(.)](\($files[.]))"] as $links
		| "| [\(.name // .tag_name)](\(.html_url)) | \(.published_at[:10]) | "
			+ (if $links == [] then "links to download.freebsd.org" else ($links | join(", ")) end) + " |"' \
		> "$tmp/rows" 2> "$tmp/err"
	then
		grep -q 'HTTP 404' "$tmp/err" && continue	# not created yet
		cat "$tmp/err" >&2
		die "cannot read the releases of $OWNER/$name"
	fi
	[ -s "$tmp/rows" ] || continue
	count=$((count + 1))
	{
		echo
		echo "## [$branch](https://github.com/$OWNER/$name/releases)"
		echo
		echo '| Release | Published | Files |'
		echo '|---|---|---|'
		cat "$tmp/rows"
	} >> "$tmp/notes"
done
[ "$count" -gt 0 ] || die "no releases found, the page is left as it is"

cat "$tmp/notes"
if [ -n "$dry" ]; then
	echo 'Dry run, nothing was changed.'
	exit 0
fi

title='All releases by branch'
id=$(gh api --paginate "repos/$repo/releases?per_page=100" \
	--jq ".[] | select(.tag_name == \"$tag\") | .id") || die "cannot read the releases of $repo"
if [ -n "$id" ]; then
	gh api -X PATCH "repos/$repo/releases/$id" -f name="$title" -F body=@"$tmp/notes" \
		--jq '"Updated: " + .html_url' || die "cannot update the page"
else
	gh api "repos/$repo/releases" -f tag_name="$tag" -f name="$title" -f make_latest=true \
		-F body=@"$tmp/notes" --jq '"Created: " + .html_url' || die "cannot create the page"
fi
