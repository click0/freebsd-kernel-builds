#!/bin/sh
# Publish ready FreeBSD archives (base.txz, kernel.txz, ...) as a GitHub release.
#
#   scripts/publish.sh [-dn] [-c commit] [-r N] [-R owner/repo] [-s url] branch arch config dir
#   scripts/publish.sh releng/15.2 amd64 click0-ROUTER /path/to/archives
#
#   branch, arch, config   a config from this repository: <branch>/<arch>/<config>
#   dir                    folder with the *.txz files and their MANIFEST;
#                          make.conf and src.conf are published too if present
#   -n   dry run: check everything and show the result, do not touch GitHub
#   -d   upload and compare, but leave the release a draft; the same command
#        without -d publishes it
#   -c   full FreeBSD src commit of the build (default: <dir>/revision.txt)
#   -r   revision, for a repeated build of the same config and commit (default: 1)
#   -R   repository for the release (default: click0/freebsd-builds-name>, see
#        release_repo below); it needs at least one commit
#   -s   where the archives were copied from, for the description
#
# The files go to a draft release, which becomes public only after GitHub reports
# the same SHA-256 for every file. If the upload breaks, run the command again:
# it continues the same draft. For a release that is already public it only rewrites
# the title and the description, if the archives are the same.
#
# Needs git and gh (logged in, or GH_TOKEN with "Contents: read and write").
# SRC_URL picks another FreeBSD src repository, as in update-stock.sh.

set -eu

SRC_URL=${SRC_URL:-https://github.com/freebsd/freebsd-src.git}
MAX_SIZE=2147483648	# GitHub: a release file must be under 2 GiB

die() { echo "publish: $*" >&2; exit 1; }
warn() { echo "publish: warning: $*" >&2; }
# release_repo <branch>: where the releases of a branch live
release_repo() {
	case $1 in
	current)  echo click0/freebsd-builds-current ;;
	stable/*) echo "click0/freebsd-builds-${1#stable/}-stable" ;;
	releng/*) echo "click0/freebsd-builds-${1#releng/}" ;;
	*) die "no release repository is set for $1, give one with -R" ;;
	esac
}

usage() { sed -n '2,/^$/s/^# \{0,1\}//p' "$0"; }

if command -v sha256sum >/dev/null 2>&1; then
	sha256_of() { sha256sum < "$1" | cut -d ' ' -f 1; }
else
	sha256_of() { sha256 -q "$1"; }
fi

# add_file <path>: remember a file to upload as "sha256 size name"
add_file() {
	name=${1##*/}
	case $name in *[!A-Za-z0-9._-]*) die "unsupported file name: $name" ;; esac
	size=$(wc -c < "$1" | tr -d ' ')
	[ "$size" -gt 0 ] || die "$name is empty"
	[ "$size" -lt "$MAX_SIZE" ] || die "$name is 2 GiB or larger, GitHub will not take it"
	sum=$(sha256_of "$1")
	echo "$sum $size $name" >> "$tmp/files"
}

# files of the release as GitHub sees them, in the format of $tmp/files
remote_files() {
	gh api --paginate "repos/$repo/releases/$id/assets?per_page=100" \
		--jq '.[] | select(.state == "uploaded")
			| "\(.digest // "" | ltrimstr("sha256:")) \(.size) \(.name)"' > "$tmp/remote.raw" ||
		die "cannot list the files of the release"
	LC_ALL=C sort "$tmp/remote.raw" > "$tmp/remote"
}

dry='' keep='' commit='' rev=1 repo='' from=''
while getopts dnc:r:R:s:h opt; do
	case $opt in
	d) keep=1 ;;
	n) dry=1 ;;
	c) commit=$OPTARG ;;
	r) rev=$OPTARG ;;
	R) repo=$OPTARG ;;
	s) from=$OPTARG ;;
	h) usage; exit 0 ;;
	*) usage >&2; exit 2 ;;
	esac
done
shift $((OPTIND - 1))
[ $# -eq 4 ] || { usage >&2; exit 2; }
branch=$1 arch=$2 config=$3 dir=$4

root=$(cd "$(dirname "$0")/.." && pwd)
source=$root/$branch/SOURCE.yml
path=$branch/$arch/$config
case $branch/$arch/$config in *..*) die "bad argument: $path" ;; esac
case $config in ''|*[!A-Za-z0-9._-]*) die "bad config name: $config" ;; esac
[ -f "$source" ] || die "unknown branch: $branch"
[ -d "$root/$branch/$arch" ] || die "$branch has no architecture $arch"
[ -f "$root/$path" ] || die "no such config in this repository: $path"
case $rev in ''|0*|*[!0-9]*) die "bad revision: $rev" ;; esac
[ -d "$dir" ] || die "no such folder: $dir"
dir=$(cd "$dir" && pwd)
[ -f "$dir/MANIFEST" ] || die "no MANIFEST in $dir"
[ -f "$dir/kernel.txz" ] || die "no kernel.txz in $dir"

if [ -f "$dir/revision.txt" ]; then
	built=$(tr -d ' \r\n' < "$dir/revision.txt")
	[ "${commit:=$built}" = "$built" ] || die "-c $commit, but revision.txt says $built"
fi
[ -n "$commit" ] || die "no revision.txt in $dir, give the FreeBSD src commit with -c"
case $commit in *[!0-9a-f]*) die "bad src commit: $commit" ;; esac
[ ${#commit} -eq 40 ] || die "need the full src commit (40 characters): $commit"

# amd64 is the default and is left out of the name
prefix=''
[ "$arch" = amd64 ] || prefix=$arch-
tag=$prefix$config-$(echo "$commit" | cut -c 1-12)-r$rev
[ -n "$repo" ] || repo=$(release_repo "$branch")

tmp=$(mktemp -d "${TMPDIR:-/tmp}/publish.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
trap 'exit 1' HUP INT TERM
: > "$tmp/files"

# --- the date of the src commit (UTC)

git init -q --bare "$tmp/git"
git -C "$tmp/git" fetch -q --depth 1 --filter=blob:none "$SRC_URL" "$commit" ||
	die "cannot get src commit $commit from $SRC_URL"
src_date=$(TZ=UTC git -C "$tmp/git" show -s --date=format-local:%Y-%m-%d --format=%cd "$commit")
[ -n "$src_date" ] || die "cannot read the date of src commit $commit"

# --- the config, exactly as it was at the build commit

config_commit=''
if grep -Fqx -- "  - $arch/$config" "$source"; then
	if grep -Fqx "src_commit: $commit" "$source"; then
		cp "$root/$path" "$tmp/$config"
	else	# the stock file here is from another src commit
		git -C "$tmp/git" remote add origin "$SRC_URL"
		git -C "$tmp/git" config remote.origin.promisor true
		git -C "$tmp/git" show "$commit:sys/$arch/conf/$config" > "$tmp/$config" ||
			die "no sys/$arch/conf/$config in src commit $commit"
	fi
else
	[ -z "$(git -C "$root" status --porcelain -- "$path")" ] ||
		die "$path has uncommitted changes, commit them first"
	config_commit=$(git -C "$root" log -1 --format=%H -- "$path")
	[ -n "$config_commit" ] || die "$path is not committed"
	cp "$root/$path" "$tmp/$config"
fi

# --- check the archives against MANIFEST (name, sha256, ... separated by tabs)

echo "Checking $dir"
cut -f 1,2 "$dir/MANIFEST" > "$tmp/manifest"
while read -r name want; do
	[ -n "$name" ] || continue
	case $name in */*) die "bad name in MANIFEST: $name" ;; esac
	[ -f "$dir/$name" ] || die "$name is in MANIFEST but not in $dir"
	add_file "$dir/$name"
	[ "$sum" = "$want" ] || die "$name does not match MANIFEST"
done < "$tmp/manifest"
grep -q ' kernel\.txz$' "$tmp/files" || die "kernel.txz is not in MANIFEST"

listed() { cut -d ' ' -f 3 "$tmp/files" | grep -Fqx -- "$1"; }
for file in "$dir"/*; do
	name=${file##*/}
	! listed "$name" || continue
	case $name in
	MANIFEST|make.conf|src.conf) add_file "$file" ;;
	revision.txt) ;;	# goes to BUILD-INFO
	*.txz)	# FreeBSD CI adds the KASAN kernels after it writes MANIFEST
		warn "$name is not in MANIFEST, so it is published unchecked"
		add_file "$file" ;;
	*) warn "$name is skipped, it is not an archive" ;;
	esac
done
add_file "$tmp/$config"

{
	echo "branch: $branch"
	echo "arch: $arch"
	echo "config: $config"
	echo "revision: $rev"
	echo "src_commit: $commit"
	echo "src_date: $src_date"
	[ -z "$config_commit" ] || echo "config_commit: $config_commit"
	echo 'sha256:'
	LC_ALL=C sort -k 3 "$tmp/files" | sed 's/^\([^ ]*\) [^ ]* \(.*\)$/  \2: \1/'
} > "$tmp/BUILD-INFO"
add_file "$tmp/BUILD-INFO"
LC_ALL=C sort -o "$tmp/files" "$tmp/files"

url=https://github.com/$repo/releases
cat > "$tmp/notes" <<NOTES
FreeBSD \`$branch\` as of **$src_date**, $arch, kernel config \`$config\`.

- src commit of $src_date: https://github.com/freebsd/freebsd-src/commit/$commit
- folder for installers: $url/download/$tag${from:+
- copied from: $from}

SHA-256 of every file is in \`BUILD-INFO\`.
NOTES

title="$branch $src_date $tag"

echo "Release $tag in $repo, titled \"$title\":"
LC_ALL=C sort -k 3 "$tmp/files" | awk '{ printf "  %12d  %s\n", $2, $3 }'
if [ -n "$dry" ]; then
	echo '--- BUILD-INFO'
	cat "$tmp/BUILD-INFO"
	echo 'Dry run, nothing was published.'
	exit 0
fi

# --- upload to a draft, compare, publish

command -v gh >/dev/null 2>&1 || die "gh is not installed"
gh api --paginate "repos/$repo/releases?per_page=100" \
	--jq ".[] | select(.tag_name == \"$tag\") | \"\(.id) \(.draft)\"" > "$tmp/found" ||
	die "cannot read the releases of $repo; does it exist, and does the token cover it?"
[ "$(wc -l < "$tmp/found")" -le 1 ] || die "several releases are named $tag, see $url"
id='' draft=''
read -r id draft < "$tmp/found" || :
if [ -z "$id" ]; then
	id=$(gh api "repos/$repo/releases" -f tag_name="$tag" -F draft=true \
		-f name="$title" -F body=@"$tmp/notes" --jq .id) ||
		die "cannot create a release in $repo"
elif [ "$draft" = true ]; then
	echo "Continuing the draft"
else
	[ -z "$keep" ] || die "$tag is already published"
	remote_files
	# BUILD-INFO may be from an older version of this script
	for list in files remote; do grep -v ' BUILD-INFO$' "$tmp/$list" > "$tmp/$list.old"; done
	cmp -s "$tmp/files.old" "$tmp/remote.old" ||
		die "$tag is already published with other files; for a new build use -r $((rev + 1))"
	gh api -X PATCH "repos/$repo/releases/$id" -f name="$title" -F body=@"$tmp/notes" --silent ||
		die "cannot update $tag"
	echo "$tag is already published, updated its title and description: $url/tag/$tag"
	exit 0
fi

remote_files
comm -23 "$tmp/files" "$tmp/remote" > "$tmp/missing"
set --
while read -r sum size name; do
	file=$dir/$name
	case $name in BUILD-INFO|"$config") file=$tmp/$name ;; esac
	set -- "$@" "$file"
done < "$tmp/missing"
if [ $# -gt 0 ]; then
	echo "Uploading $# files"
	gh release upload "$tag" -R "$repo" --clobber "$@" ||
		die "upload failed, the release stays a draft; run the command again to continue"
fi

remote_files
if ! cmp -s "$tmp/files" "$tmp/remote"; then
	diff "$tmp/files" "$tmp/remote" >&2 || :
	die "files on GitHub differ (< local, > GitHub), the release stays a draft"
fi
if [ -n "$keep" ]; then
	echo "All files match. $tag is left as a draft, see $url"
	exit 0
fi
gh api -X PATCH "repos/$repo/releases/$id" -F draft=false --silent ||
	die "cannot publish the draft, run the command again"
echo "Published: $url/tag/$tag"
