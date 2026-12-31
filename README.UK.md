# Конфіги ядра FreeBSD

[In English](README.md)

Стокові конфіги ядра FreeBSD для кількох гілок поруч із власними,
щоб порівнювати їх і шукати опції без завантаження FreeBSD src.

Це скелет: збірок і готових архівів тут поки немає.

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

## Ліцензія

Репозиторій має ліцензію [BSD 3-Clause](LICENSE). Стокові файли взято з FreeBSD,
у них лишаються власні копірайти та ліцензії.
