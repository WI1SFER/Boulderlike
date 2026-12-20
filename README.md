# Boulderlike

Клон **Boulder Dash** (First Star Software, 1984) для семестрового проекта.

Ядро — C11 без единой сторонней зависимости, кроме встроенного Lua 5.4.7.
Вся игровая логика — в Lua-скрипте. Один и тот же код собирается под
Windows, Linux и Web (WASM).

## Что сделано

| Порт | Процессор | Графика | Ввод | Сборка | Запуск |
|---|---|---|---|---|---|
| `win32` | x86-64 | GDI, `StretchDIBits`, 8bpp DIB | клавиатура, мышь | `build.bat` | `build\win32\boulder.exe` |
| `linux_term` | x86-64 | ANSI-терминал, xterm-256 | клавиатура | `build-linux.bat` | `run-linux.bat` |
| `wasm` | wasm32 | Canvas 2D, `putImageData` | клавиатура, мышь, touch | `build-wasm.bat` | `build\wasm\boulder.html` |

Требования методички закрыты тремя портами: 3 категории ОС (Windows, Unix,
Web), 2 разрядности (64 и 32 бита), 3 вида графики (терминал, индексированный
8bpp ретро-формат, современный GDI/Canvas), 3 вида ввода (клавиатура, мышь,
touch). Четвёртый, headless-порт `null` (`boulder_null`) окна не открывает и
служит для проверки логики.

## Быстрый старт

### Всё одной командой (Windows)

Нужны только Git и Python 3 — остальное скрипт проверит и доустановит сам
(WinLibs, Emscripten SDK, WSL Ubuntu), затем соберёт все три платформы:

```bat
git clone https://github.com/WI1SFER/Boulderlike.git
cd Boulderlike
setup.bat
```

Подробности, что именно ставится и что пропускается, — в `SETUP.md`.
Пересобрать всё без установки можно командой `build-all.bat`.

### Windows

```bat
build.bat
build\win32\boulder.exe
```

### Linux (через WSL2)

```bat
build-linux.bat
run-linux.bat
```

`run-linux.bat` сам находит дистрибутив `Ubuntu*` и запускает терминальный
порт (можно запускать двойным кликом, из CMD, PowerShell или терминала
VS Code). Или внутри WSL:

```bash
./build-linux.sh
./build/linux/boulder_term
```

### Web

```bat
build-wasm.bat
start build\wasm\boulder.html
```

Или через локальный сервер:

```bat
cd build\wasm
python -m http.server 8000
```

Затем открыть <http://localhost:8000/boulder.html>.

Сборка — один самодостаточный файл `boulder.html` (~390 КБ): WASM внутри,
никаких внешних запросов, можно открыть прямо с диска.

## Управление

| Действие | Клавиши | Мышь / тач |
|---|---|---|
| Движение | стрелки, WASD | свайп (только touch) |
| Пауза | Space | клик, тап |
| Рестарт уровня | R | — |
| Следующий уровень после победы | любая игровая клавиша: Space, R, стрелки, WASD; в Linux также Enter | клик, тап |
| Выход | Esc; в Linux также Q | — |

Раскладка понимается и русская: ЦФЫВ работают как WASD, К — как R, Й — как Q
(в Linux-порте). На последнем уровне `R` на экране победы перезапускает игру.

В Linux-порте поверх сетки рисуются читаемые панели `PAUSED`,
`LEVEL COMPLETE` (+ подсказка `ANY KEY - NEXT LEVEL` или `R - RESTART`),
`OUT OF TIME` и `YOU DIED`.

## Как это устроено

```
core/          ядро на C11 — не знает ни одной платформы
  pal.h        контракт: video, input, time, fs, log
  core.c       главный цикл, фиксированный шаг 50 мс
  gfx.c        кадровый буфер 320×200×8bpp, блит, шрифт 5×7
  level.c      побайтовый разбор .lvl (не зависит от порядка байт)
  vm.c         мост C ↔ Lua: 17 привязок, ничего больше
  game.c       состояние и отрисовка (правил здесь нет)
  util.c       xorshift32 + CRC32
  assets.c     сгенерирован из game/ и tools/gen_assets.py
game/
  main.lua     вся игровая логика
  levels/      три уровня в текстовом формате
platform/
  win32/       GDI
  linux_term/  ANSI-терминал (256 цветов)
  wasm/        Emscripten + Canvas 2D
  null/        без окна, для проверки логики (--check, --sim, --run)
third_party/
  lua/         исходники Lua 5.4.7
tools/
  gen_assets.py  генерирует core/assets.c из game/ и палитры
  env.bat        находит WinLibs и Python для .bat-скриптов
  wslenv.bat     находит WSL Ubuntu и путь к проекту внутри WSL
  verify.bat     проверяет собранные бинарники (--check, --sim 5)
  setup.ps1      логика setup.bat
```

В корне лежат скрипты сборки и запуска: `setup.bat`, `build-all.bat`,
`build.bat`, `build-linux.bat`, `build-linux.sh`, `build-wasm.bat`,
`run-linux.bat`.

### Контракт платформы

Ядро не содержит ни одного `#ifdef` по платформе. Всё, что зависит от ОС,
приходит через `struct pal` из `core/pal.h`: пять подсистем — видео, ввод,
время, файловая система, лог. Кадр всегда `uint8_t[320*200]` с индексами
палитры, ровно формат VGA mode 13h.

Поэтому добавление порта — это один файл `platform/<имя>/main.c`, который
заполняет пять указателей на функции и вызывает `core_run()`.

### Границы Lua

Lua получает только таблицу `core` из 17 функций: чтение/запись клетки,
позиция игрока, счётчики, выход, ГПСЧ, лог. Видео, ввода, времени и файлов
в Lua нет вообще — `io`, `os`, `dofile`, `loadfile` удалены из глобальной
таблицы при инициализации. Правила игры не могут ничего сломать в платформе.

### Детерминизм

Логика воспроизводима побитово на всех платформах: xorshift32 вместо
`rand()`, побайтовый разбор уровней, побайтовый CRC32. Проверка:

```
boulder_null --sim 5
```

на Windows, Linux и Web (WASM) даёт одно и то же:

```
sim ticks=5 status=0 player=(4,3) collected=0 exit_open=0 crc=8020385e
```

### Проверка логики без окна

`boulder_null` умеет прогонять игру без графики:

| Ключ | Что делает |
|---|---|
| `--sim N` | N тиков по фиксированному сценарию, печатает CRC кадра |
| `--check` | обход в ширину: проверяет, что алмазы и выход достижимы на всех уровнях |
| `--run "RRDD"` | выполняет сценарий: `R/D/L/U` — ходы, `.` — пропуск тика, печатает сетку |
| `--frames` | 200 кадров отрисовки первого уровня, печатает CRC |

```
> boulder_null --check
level 0 (level01.lvl): reachable: diamonds=4/4 exit=yes
level 1 (level02.lvl): reachable: diamonds=5/5 exit=yes
level 2 (level03.lvl): reachable: diamonds=5/5 exit=yes
```

Прохождение первого уровня целиком:

```
> boulder_null --run "DDDDDDDRRRRRRRRRRRRUUUUUUUULLLLLLLLRDDDDDDDR" --level 0
script=DDDDDDDRRRRRRRRRRRRUUUUUUUULLLLLLLLRDDDDDDDR status=1 player=(9,8) collected=4/4 exit_open=1 score=140
```

`status=1` — победа.

## Уровни

Текстовый формат, читается побайтово:

```
name=Level 1 - First Dig
diamonds=4
time=150
map=
####################
#..................#
#..P...............#
#..................#
#....O.......O.....#
...
```

Символы: `.` пусто, `:` земля, `#` стена, `O` камень, `*` алмаз,
`A` амёба, `F` светляк, `B` бабочка, `E` выход, `P` старт игрока.

Ассеты (`core/assets.c`) пересобираются автоматически при каждой сборке,
если в системе есть Python 3. Перегенерировать вручную:

```bash
python tools/gen_assets.py
```

## Сборка вручную

```bash
cmake -S . -B build/win32 -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build/win32
```

Для WASM используется `emcmake cmake` — см. `build-wasm.bat`.

## Документация

- `SETUP.md` — установка с нуля одной командой (`setup.bat`), ручная
  установка, запуск и управление.

## Ограничения

- Звука, анимаций, меню и редактора уровней нет — исключены из объёма работ.
- Отдельного тест-фреймворка нет: проверки встроены в `boulder_null`
  (`--check`, `--sim`, `--run`).
- Порт DOS (i386, VGA mode 13h) не реализован: требования закрыты тремя
  готовыми портами, DOS добавил бы только четвёртую ОС.
