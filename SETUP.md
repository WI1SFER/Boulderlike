# Установка и сборка с нуля

## Одной командой

Нужны только **Git** и **Python 3** (обычно уже установлены). Всё остальное
скрипт проверит и доустановит сам.

```bat
git clone https://github.com/WI1SFER/Boulderlike.git
cd Boulderlike
setup.bat
```

`setup.bat` можно просто дважды щёлкнуть в проводнике. В PowerShell — `.\setup.bat`.

Скрипт работает и в CMD, и в PowerShell, и в терминале VS Code.

## Что делает setup.bat

1. Проверяет **Git** и **Python 3**. Если они уже есть — шаг пропускается.
2. Проверяет **gcc, cmake, ninja**. Если чего-то нет — ставит недостающее
   через `winget` (WinLibs ставит gcc + cmake + ninja одним пакетом).
3. Проверяет **Emscripten SDK (emsdk)**. Если его нет — клонирует и
   активирует; если уже установлен и `emcc` работает — пропускает.
4. Проверяет **WSL Ubuntu**. Если дистрибутива нет — запрашивает права
   администратора (UAC) **только для его установки**, затем ставит внутри
   Ubuntu `build-essential cmake ninja-build`. Если всё уже стоит — пропускает.
5. Запускает `build-all.bat`: собирает Windows, Linux и Web из исходников
   и проверяет `--check` и `--sim 5` (ожидаемый CRC `8020385e`).

Лог установки: `%TEMP%\boulderlike-setup.log`.

## Что нужно на ПК

- Windows 10/11, интернет, ~4 ГБ свободного места.
- Git и Python 3 (если Python нет — скрипт попробует поставить его сам).
- Подтверждение UAC, если WSL Ubuntu ещё не установлена.
- Если после установки WSL Windows попросит перезагрузку — перезагрузите ПК
  и запустите `setup.bat` ещё раз: уже выполненные шаги будут пропущены.

Ожидаемый итог:

```text
[OK] Windows: --check passed, --sim 5 -> crc=8020385e
[OK] Linux: --check passed, --sim 5 -> crc=8020385e
[OK] Web: --check passed, --sim 5 -> crc=8020385e
[OK] Built 3/3 platforms, all checks passed.
[OK] All platforms built and verified.
```

## Запуск собранного

```powershell
.\build\win32\boulder.exe          # Windows
start .\build\wasm\boulder.html    # Web (один самодостаточный файл)
.\run-linux.bat                    # Linux (ANSI-терминал в WSL), можно двойным кликом
```

`run-linux.bat` сам находит дистрибутив `Ubuntu*` и запускает
`build/linux/boulder_term`. Если хочется запустить Linux-порт вручную:

```bat
wsl -d Ubuntu -- bash -lc "cd '/mnt/c/Users/<Имя>/Boulderlike/build/linux' && ./boulder_term"
```

Или интерактивно: `wsl -d Ubuntu`, затем
`cd /mnt/c/Users/<Имя>/Boulderlike/build/linux && ./boulder_term`
(путь зависит от того, куда склонирован проект).

### Управление

| Действие | Клавиши |
|---|---|
| Движение | стрелки, WASD (русская раскладка: ЦФЫВ) |
| Пауза | Space |
| Рестарт уровня | R (русская: К) |
| Следующий уровень после победы | Space, R, стрелки, WASD; в Linux также Enter |
| Выход | Esc; в Linux также Q (русская: Й) |

В Linux-порте русская раскладка поддерживается: `ц/ф/ы/в` — движение,
`к` — рестарт, `й` — выход. Пауза и экраны победы/смерти рисуются читаемой
текстовой панелью (`PAUSED`, `LEVEL COMPLETE`, `OUT OF TIME`, `YOU DIED`).
На последнем уровне `R` на экране победы перезапускает игру.

## Если что-то уже установлено

Скрипт идемпотентен: каждый компонент проверяется отдельно.

| Компонент | Как проверяется | Если уже есть |
|---|---|---|
| Git | `git --version` | `[skip]` |
| Python 3 | `python` или `py -3` | `[skip]` |
| gcc | `gcc --version` | `[skip]` |
| cmake | `cmake --version` | `[skip]` |
| ninja | `ninja --version` | `[skip]` |
| emsdk | `emcc --version` через `emsdk_env.bat` | `[skip]` |
| WSL Ubuntu | `wsl -l -q` содержит `Ubuntu*` | `[skip]` |
| Пакеты apt в Ubuntu | `gcc`, `cmake`, `ninja` внутри WSL | `[skip]` |

Если gcc уже есть, но нет cmake или ninja — WinLibs не ставится, ставится
только недостающий пакет.

## Нюансы

- **Запускайте от обычного пользователя** (двойной клик). Если Ubuntu ещё нет,
  скрипт сам покажет UAC только для её установки. WinLibs, emsdk и сборка
  должны идти от обычного пользователя: сборка от администратора создаёт
  `boulder_null.js` с ACL только для администраторов. Если всё же запустить
  от админа, скрипт после сборки выдаст права на `build\` текущему
  пользователю.
- **Python из Microsoft Store.** Если `python --version` открывает Store —
  Параметры → Приложения → Дополнительные параметры приложений → Псевдонимы
  для выполнения приложений → выключить `python.exe` и `python3.exe`.
  Скрипт также сам подставляет настоящий `python.exe` в PATH, если находит его.
- **WSL Ubuntu уже есть, но не запускается.** Откройте Ubuntu из меню Пуск
  один раз, завершите создание пользователя и повторите `setup.bat`.
- **Дистрибутив по умолчанию — `docker-desktop`.** Это не мешает: скрипты
  сами находят первый дистрибутив `Ubuntu*`. Если Ubuntu названа иначе,
  задайте `BOULDER_WSL_DISTRO`.
- **Первая сборка Linux** идёт во внутренней ФС WSL (`~/.cache/boulderlike`),
  готовые бинарники копируются в `build\linux`. Это обход ошибки
  `chmod: Operation not permitted` на `/mnt/c` в WSL 3.x + CMake 4.x.
- **Клонируйте через `git clone`, а не ZIP.** `.gitattributes` гарантирует LF
  для `*.sh` и CRLF для `*.bat`; ZIP может испортить переводы строк.
- **Node.js не обязателен.** Проверка Web берёт Node из emsdk.
- **Антивирус** может замедлить распаковку WinLibs и emsdk — просто подождите.
- **Повторный запуск** занимает секунды: все компоненты пропускаются,
  сборка инкрементальная.
- Сборка идёт в `build\`, он в `.gitignore`; `git status` остаётся чистым.

## Ручная установка (если не хочется запускать setup.bat)

В CMD или PowerShell:

```bat
winget install --id BrechtSanders.WinLibs.POSIX.UCRT -e
```

Emscripten (один раз):

```bat
cd /d "%USERPROFILE%"
git clone https://github.com/emscripten-core/emsdk.git emsdk
cd emsdk
emsdk.bat install latest
emsdk.bat activate latest
```

WSL Ubuntu (в терминале от администратора):

```bat
wsl --install -d Ubuntu
```

Затем внутри Ubuntu:

```bash
sudo apt update && sudo apt install -y build-essential cmake ninja-build
```

И сборка:

```bat
cd /d "%USERPROFILE%\Boulderlike"
build-all.bat
```
