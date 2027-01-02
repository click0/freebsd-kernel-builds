# FreeBSD kernel configs

[Українською](README.UK.md)

Stock FreeBSD kernel configs for several branches, side by side with custom ones,
so that you can compare them and look up options without a FreeBSD src checkout.

## Ready archives

They are in the releases of a separate repository for each branch:

| Branch | Latest archives | All releases |
|---|---|---|
| `current` | [latest](https://github.com/click0/freebsd-builds-current/releases/latest) | [all](https://github.com/click0/freebsd-builds-current/releases) |
| `stable/15` | [latest](https://github.com/click0/freebsd-builds-15-stable/releases/latest) | [all](https://github.com/click0/freebsd-builds-15-stable/releases) |
| `stable/14` | [latest](https://github.com/click0/freebsd-builds-14-stable/releases/latest) | [all](https://github.com/click0/freebsd-builds-14-stable/releases) |
| `releng/15.2` | [latest](https://github.com/click0/freebsd-builds-15.2/releases/latest) | [all](https://github.com/click0/freebsd-builds-15.2/releases) |
| `releng/15.1` | [latest](https://github.com/click0/freebsd-builds-15.1/releases/latest) | [all](https://github.com/click0/freebsd-builds-15.1/releases) |
| `releng/14.5` | [latest](https://github.com/click0/freebsd-builds-14.5/releases/latest) | [all](https://github.com/click0/freebsd-builds-14.5/releases) |
| `releng/14.4` | [latest](https://github.com/click0/freebsd-builds-14.4/releases/latest) | [all](https://github.com/click0/freebsd-builds-14.4/releases) |

Everything on one page: [all releases by branch](https://github.com/click0/freebsd-kernel-builds/releases/tag/index).

## Layout

Folders are named after the [FreeBSD src](https://cgit.freebsd.org/src/) branches.
The one exception is `current/`, which is the src branch `main` (FreeBSD-CURRENT).

| Folder | src branch | Architectures |
|---|---|---|
| `current/` | `main` | amd64, arm64, arm |
| `stable/15/` | `stable/15` | amd64, arm64, arm |
| `stable/14/` | `stable/14` | amd64, arm64, arm, i386 |
| `stable/13/` | `stable/13` | amd64, arm64, arm, i386 |
| `releng/15.2/`, `releng/15.1/` | same name | amd64, arm64, arm |
| `releng/14.5/`, `releng/14.4/` | same name | amd64, arm64, arm, i386 |

i386 stops at 14: FreeBSD 15 no longer supports it as a platform.

Inside each branch:

```
releng/15.2/
├── SOURCE.yml        src commit, version and the list of stock files
├── global/
│   ├── NOTES         options for all architectures (sys/conf/NOTES)
│   ├── NOTES.x86     options shared by amd64 and i386 (sys/x86/conf/NOTES)
│   └── std.*         parts that stock configs include (sys/conf/std.*)
├── amd64/            everything from sys/amd64/conf: NOTES, GENERIC, MINIMAL, ...
├── arm64/
└── arm/
```

In the root:

- `builds.yml` - what to build: branch, architecture, config and src commit (draft format).
- `aliases.yml` - short names for third-party configs and archives (draft format).
- `scripts/update-stock.sh` - refreshes the stock files from FreeBSD src.
- `scripts/publish.sh` - publishes ready archives as a GitHub release.
- `scripts/snapshot-links.sh` - makes a release that links to an official snapshot.
- `scripts/update-index.sh` - updates the page with links to all releases; the
  [index workflow](.github/workflows/index.yaml) runs it every 6 hours.

## Custom configs

A custom config goes next to the stock ones and is named `<owner>-<CONFIG>`,
for example `releng/15.2/amd64/click0-ROUTER`. The prefix keeps it from clashing
with stock files and with configs of other people. Use the same name in `ident`:

```
include GENERIC
ident   click0-ROUTER

options IPFIREWALL
```

Do not edit stock files, the next refresh overwrites them.

Compare a config with the stock one, or find what an option does:

```sh
diff -u releng/15.2/amd64/GENERIC releng/15.2/amd64/click0-ROUTER
grep -rn -B 10 IPFIREWALL releng/15.2/global releng/15.2/amd64/NOTES
diff -u releng/15.1/amd64/GENERIC releng/15.2/amd64/GENERIC
```

To build it, copy the file to the same place in a src checkout of that branch:

```sh
cp releng/15.2/amd64/click0-ROUTER /usr/src/sys/amd64/conf/
make -C /usr/src buildkernel KERNCONF=click0-ROUTER
```

## Refreshing stock files

```sh
scripts/update-stock.sh                        # all branches
scripts/update-stock.sh current stable/15      # only these
scripts/update-stock.sh releng/15.2@<commit>   # an exact src commit (full hash)
```

The script needs `git`. It replaces only the files listed in `SOURCE.yml` and leaves
custom configs alone. By default it reads the [FreeBSD mirror on GitHub](https://github.com/freebsd/freebsd-src); set `SRC_URL` to use another one.

## Publishing archives

Archives are built elsewhere and published as GitHub releases, in a separate
repository for each branch, so this one has
only a [page with links](https://github.com/click0/freebsd-kernel-builds/releases/tag/index) to them:

| Branch | Repository |
|---|---|
| `current` | `freebsd-builds-current` |
| `stable/15`, ... | `freebsd-builds-15-stable`, ... |
| `releng/15.2`, ... | `freebsd-builds-15.2`, ... |

```sh
scripts/publish.sh -n releng/15.2 amd64 click0-ROUTER /path/to/archives   # check only
scripts/publish.sh releng/15.2 amd64 click0-ROUTER /path/to/archives
```

The folder needs the `*.txz` files and their `MANIFEST`. The src commit comes from
`revision.txt` or `-c <commit>`. The script checks the archives, adds the kernel config
and `BUILD-INFO`, uploads everything to a draft release and makes it public only when
GitHub reports the same SHA-256 for every file. If the upload breaks, run it again.
With `-d` the release stays a draft, and `-R <owner>/<repo>` picks another repository.

The release is named `<config>-<src commit>-r<N>`, with the architecture in front
unless it is amd64; the title and the description also give the date of the src commit.
For a published release the same command only rewrites them. The script needs `git` and [`gh`](https://cli.github.com/) with write
access to the release repository, which must have at least one commit (a README is enough).
All options: `scripts/publish.sh -h`.

### Copying a FreeBSD CI build or an official release

The [release workflow](.github/workflows/release.yaml) copies ready archives from
[FreeBSD CI](https://artifact.ci.freebsd.org/snapshot/) without building anything.
CI has only `current`, `stable/15` and `stable/14`, built with `GENERIC`. For `releng/*`
the workflow copies the [official release](https://download.freebsd.org/releases/), which
does not have the patches that came after it (`-p1`, ...). `stable/13` has neither source.

Start it in the repository of the branch, and the release appears there, by default as
a draft: Actions > release > Run workflow.
Those repositories hold only a small workflow that calls the one here, so no extra
token is needed. Started in this repository, it makes the release here.

### Linking to an official snapshot

`scripts/snapshot-links.sh stable/15` makes a release that only links to the archives of the
latest [official snapshot](https://download.freebsd.org/snapshots/amd64/) (amd64). In the
repositories of `stable/15` and `stable/14`: Actions > snapshot > Run workflow. FreeBSD
replaces a snapshot with each new one under the same address, so the notes keep the SHA-256 sums.

## License

The repository is under the [BSD 3-Clause License](LICENSE). Stock files come from FreeBSD
and keep their own copyright and license notices.
