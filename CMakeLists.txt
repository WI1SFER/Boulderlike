cmake_minimum_required(VERSION 3.20)
project(boulderlike VERSION 1.0.0 LANGUAGES C)

set(CMAKE_C_STANDARD 11)
set(CMAKE_C_STANDARD_REQUIRED ON)
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR})

if(MSVC)
    add_compile_options(/W4)
else()
    add_compile_options(-Wall -Wextra -Wno-unused-parameter)
endif()

# ---------------------------------------------------------------- Lua 5.4.7
# Исходники Lua лежат в third_party/lua/src, внешние зависимости не нужны.
set(LUA_DIR ${CMAKE_SOURCE_DIR}/third_party/lua)
file(GLOB LUA_SRC ${LUA_DIR}/src/*.c)
list(FILTER LUA_SRC EXCLUDE REGEX "/(lua|luac|onelua)\\.c$")

add_library(lua STATIC ${LUA_SRC})
target_include_directories(lua PUBLIC ${LUA_DIR}/src)

# ---------------------------------------------------------------- ассеты
# tools/gen_assets.py собирает из game/main.lua, game/levels/*.lvl и палитры
# один C-файл. Если в системе есть Python 3, файл генерируется при каждой
# сборке в каталог сборки (исходники не изменяются) — правки Lua и уровней
# всегда попадают в бинарник. Если Python нет, берётся уже сгенерированный
# core/assets.c из репозитория.
set(ASSETS_C ${CMAKE_SOURCE_DIR}/core/assets.c)
set(ASSETS_MODE "prebuilt core/assets.c (Python 3 not found)")

find_package(Python3 COMPONENTS Interpreter QUIET)
if(Python3_Interpreter_FOUND)
    set(ASSETS_GEN ${CMAKE_BINARY_DIR}/generated/assets.c)
    file(GLOB ASSET_LEVELS CONFIGURE_DEPENDS ${CMAKE_SOURCE_DIR}/game/levels/*.lvl)
    add_custom_command(
        OUTPUT ${ASSETS_GEN}
        COMMAND ${CMAKE_COMMAND} -E make_directory ${CMAKE_BINARY_DIR}/generated
        COMMAND Python3::Interpreter ${CMAKE_SOURCE_DIR}/tools/gen_assets.py --out ${ASSETS_GEN}
        DEPENDS ${CMAKE_SOURCE_DIR}/tools/gen_assets.py
                ${CMAKE_SOURCE_DIR}/game/main.lua
                ${ASSET_LEVELS}
        COMMENT "Generating assets (tools/gen_assets.py)"
        VERBATIM)
    set(ASSETS_C ${ASSETS_GEN})
    set(ASSETS_MODE "generated from game/ (${Python3_EXECUTABLE})")
elseif(NOT EXISTS ${ASSETS_C})
    message(FATAL_ERROR
        "core/assets.c is missing and Python 3 was not found. "
        "Install Python 3 or run: python tools/gen_assets.py")
endif()
message(STATUS "Assets: ${ASSETS_MODE}")

# ---------------------------------------------------------------- ядро
set(CORE_SRC
    core/core.c
    core/gfx.c
    core/util.c
    core/level.c
    core/game.c
    core/vm.c
    ${ASSETS_C}
)

add_library(core STATIC ${CORE_SRC})
target_include_directories(core PUBLIC
    ${CMAKE_SOURCE_DIR}/core
    ${LUA_DIR}/src)
target_link_libraries(core PUBLIC lua)
if(NOT WIN32)
    target_link_libraries(core PUBLIC m)
endif()

# ---------------------------------------------------------------- платформы
if(WIN32)
    # Windows: Win32 + GDI -> boulder.exe
    add_executable(boulder platform/win32/main.c)
    target_link_libraries(boulder PRIVATE core)
    if(MINGW)
        target_link_options(boulder PRIVATE -mwindows)
    endif()
    set_target_properties(boulder PROPERTIES OUTPUT_NAME "boulder")
endif()

if(UNIX AND NOT EMSCRIPTEN)
    # Linux: ANSI-терминал -> boulder_term.
    # Emscripten тоже выставляет UNIX, поэтому его явно исключаем.
    add_executable(boulder_term platform/linux_term/main.c)
    target_link_libraries(boulder_term PRIVATE core)
endif()

if(EMSCRIPTEN)
    # Web: WebAssembly + Canvas 2D -> один самодостаточный boulder.html
    add_executable(boulder platform/wasm/main.c)
    target_link_libraries(boulder PRIVATE core)
    set_target_properties(boulder PROPERTIES
        OUTPUT_NAME "boulder"
        SUFFIX ".html")
    target_link_options(boulder PRIVATE
        -sWASM=1
        -sSINGLE_FILE=1
        -sALLOW_MEMORY_GROWTH=0
        -sINITIAL_MEMORY=33554432
        -sMODULARIZE=0
        -sEXPORTED_RUNTIME_METHODS=['ccall','cwrap']
        -sENVIRONMENT=web
        --shell-file=${CMAKE_SOURCE_DIR}/platform/wasm/index.html
    )
endif()

# ---------------------------------------------------------------- headless
# boulder_null: логика без окна (--check, --sim, --run). Собирается везде.
add_executable(boulder_null platform/null/main.c)
target_link_libraries(boulder_null PRIVATE core)
if(EMSCRIPTEN)
    # Под Emscripten boulder_null собирается как Node.js-программа:
    # node build/wasm/boulder_null.js --check  — проверка WASM-логики.
    target_link_options(boulder_null PRIVATE -sENVIRONMENT=node)
endif()
