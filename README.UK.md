# Конфіги ядра FreeBSD

[In English](README.md)

Стокові конфіги ядра FreeBSD для кількох гілок поруч із власними,
щоб порівнювати їх і шукати опції без завантаження FreeBSD src.

## Готові архіви

Вони лежать у релізах окремого репозиторію для кожної гілки:

| Гілка | Найновіші архіви | Усі релізи |
|---|---|---|
| `current` | [найновіші](https://github.com/click0/freebsd-builds-current/releases/latest) | [усі](https://github.com/click0/freebsd-builds-current/releases) |
| `stable/15` | [найновіші](https://github.com/click0/freebsd-builds-15-stable/releases/latest) | [усі](https://github.com/click0/freebsd-builds-15-stable/releases) |
| `stable/14` | [найновіші](https://github.com/click0/freebsd-builds-14-stable/releases/latest) | [усі](https://github.com/click0/freebsd-builds-14-stable/releases) |
| `releng/15.2` | [найновіші](https://github.com/click0/freebsd-builds-15.2/releases/latest) | [усі](https://github.com/click0/freebsd-builds-15.2/releases) |
| `releng/15.1` | [найновіші](https://github.com/click0/freebsd-builds-15.1/releases/latest) | [усі](https://github.com/click0/freebsd-builds-15.1/releases) |
| `releng/14.5` | [найновіші](https://github.com/click0/freebsd-builds-14.5/releases/latest) | [усі](https://github.com/click0/freebsd-builds-14.5/releases) |
| `releng/14.4` | [найновіші](https://github.com/click0/freebsd-builds-14.4/releases/latest) | [усі](https://github.com/click0/freebsd-builds-14.4/releases) |

Усе на одній сторінці: [усі релізи за гілками](https://github.com/click0/freebsd-kernel-builds/releases/tag/index).

## Структура

Теки названо так само, як гілки [FreeBSD src](https://cgit.freebsd.org/src/).
Єдиний виняток - `current/`: це гілка `main` (FreeBSD-CURRENT).

| Тека | Гілка src | Архітектури |
|---|---|---|
| `current/` | `main` | amd64, arm64, arm |
| `stable/15/` | `stable/15` | amd64, arm64, arm |
| `stable/14/` | `stable/14` | amd64, arm64, arm, i386 |
| `stable/13/` | `stable/13` | amd64, arm64, arm, i386 |
| `releng/15.2/`, `releng/15.1/` | така сама назва | amd64, arm64, arm |
| `releng/14.5/`, `releng/14.4/` | така сама назва | amd64, arm64, arm, i386 |

i386 є лише до 14: FreeBSD 15 більше не підтримує цю платформу.

Усередині кожної гілки:

```
releng/15.2/
├── SOURCE.yml        коміт src, версія та список стокових файлів
├── global/
│   ├── NOTES         опції для всіх архітектур (sys/conf/NOTES)
│   ├── NOTES.x86     спільні опції amd64 та i386 (sys/x86/conf/NOTES)
│   └── std.*         частини, які підключають стокові конфіги (sys/conf/std.*)
├── amd64/            усе з sys/amd64/conf: NOTES, GENERIC, MINIMAL, ...
├── arm64/
└── arm/
```

У корені:

- `builds.yml` - що збирати: гілка, архітектура, конфіг і коміт src (чернетка формату).
- `aliases.yml` - короткі назви для сторонніх конфігів та архівів (чернетка формату).
- `scripts/update-stock.sh` - оновлює стокові файли з FreeBSD src.
- `scripts/publish.sh` - публікує готові архіви як реліз на GitHub.
- `scripts/snapshot-links.sh` - робить реліз із посиланнями на офіційний снапшот.
- `scripts/update-index.sh` - оновлює сторінку з посиланнями на всі релізи;
  [workflow index](.github/workflows/index.yaml) запускає його кожні 6 годин.

## Власні конфіги

Власний конфіг лежить поруч зі стоковими й називається `<owner>-<CONFIG>`,
наприклад `releng/15.2/amd64/click0-ROUTER`. Завдяки префіксу він не конфліктує
зі стоковими файлами та конфігами інших людей. В `ident` вкажіть ту саму назву:

```
include GENERIC
ident   click0-ROUTER

options IPFIREWALL
```

Стокові файли не редагуйте: наступне оновлення їх перезапише.

Порівняти конфіг зі стоковим або знайти, що робить опція:

```sh
diff -u releng/15.2/amd64/GENERIC releng/15.2/amd64/click0-ROUTER
grep -rn -B 10 IPFIREWALL releng/15.2/global releng/15.2/amd64/NOTES
diff -u releng/15.1/amd64/GENERIC releng/15.2/amd64/GENERIC
```

Щоб зібрати ядро, скопіюйте файл у те саме місце в src цієї гілки:

```sh
cp releng/15.2/amd64/click0-ROUTER /usr/src/sys/amd64/conf/
make -C /usr/src buildkernel KERNCONF=click0-ROUTER
```

## Оновлення стокових файлів

```sh
scripts/update-stock.sh                        # усі гілки
scripts/update-stock.sh current stable/15      # лише ці
scripts/update-stock.sh releng/15.2@<commit>   # точний коміт src (повний хеш)
```

Скрипту потрібен `git`. Він замінює лише файли зі списку в `SOURCE.yml`, а власні
конфіги не чіпає. Типово він читає [дзеркало FreeBSD на GitHub](https://github.com/freebsd/freebsd-src); інше можна задати через `SRC_URL`.

## Публікація архівів

Архіви збираються деінде й публікуються як релізи GitHub в окремому репозиторії
для кожної гілки, тому тут є лише
[сторінка з посиланнями](https://github.com/click0/freebsd-kernel-builds/releases/tag/index) на них:

| Гілка | Репозиторій |
|---|---|
| `current` | `freebsd-builds-current` |
| `stable/15`, ... | `freebsd-builds-15-stable`, ... |
| `releng/15.2`, ... | `freebsd-builds-15.2`, ... |

```sh
scripts/publish.sh -n releng/15.2 amd64 click0-ROUTER /path/to/archives   # лише перевірка
scripts/publish.sh releng/15.2 amd64 click0-ROUTER /path/to/archives
```

У теці мають бути файли `*.txz` та їхній `MANIFEST`. Коміт src береться з `revision.txt`
або з `-c <commit>`. Скрипт перевіряє архіви, додає конфіг ядра та `BUILD-INFO`,
завантажує все в чернетку релізу й відкриває її лише тоді, коли GitHub показує той самий
SHA-256 для кожного файлу. Якщо завантаження обірвалося, запустіть команду ще раз.
З `-d` реліз лишається чернеткою, а `-R <owner>/<repo>` задає інший репозиторій.

Реліз називається `<config>-<коміт src>-r<N>`, для всіх архітектур, крім amd64, спереду
стоїть архітектура. У заголовку й описі є також дата коміту src. Для вже опублікованого
релізу та сама команда лише оновлює їх. Потрібні `git` і [`gh`](https://cli.github.com/) з правом запису
в репозиторій релізів, де має бути хоча б один коміт (досить README).
Усі параметри: `scripts/publish.sh -h`.

### Копія збірки з CI FreeBSD або офіційного релізу

[Workflow release](.github/workflows/release.yaml) копіює готові архіви з
[CI FreeBSD](https://artifact.ci.freebsd.org/snapshot/) і нічого не збирає.
На CI є лише `current`, `stable/15` і `stable/14`, зібрані з `GENERIC`. Для `releng/*`
workflow копіює [офіційний реліз](https://download.freebsd.org/releases/), у якому немає
пізніших виправлень (`-p1`, ...). Для `stable/13` немає жодного з цих джерел.

Запускайте його в репозиторії потрібної гілки, і реліз з'явиться там, типово як чернетка:
Actions > release > Run workflow.
У тих репозиторіях є лише невеликий workflow, який викликає цей, тому окремий токен
не потрібен. Якщо запустити його в цьому репозиторії, реліз створиться тут.

### Посилання на офіційний снапшот

`scripts/snapshot-links.sh stable/15` створює реліз, у якому є лише посилання на архіви
останнього [офіційного снапшота](https://download.freebsd.org/snapshots/amd64/) (amd64).
У репозиторіях `stable/15` і `stable/14`: Actions > snapshot > Run workflow. FreeBSD замінює
снапшот новим за тією самою адресою, тому в описі релізу збережено суми SHA-256.

## Ліцензія

Репозиторій має ліцензію [BSD 3-Clause](LICENSE). Стокові файли взято з FreeBSD,
у них лишаються власні копірайти та ліцензії.
