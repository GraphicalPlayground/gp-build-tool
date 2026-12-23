---
sidebar_position: 2
title: Third Party Management
description: How GPBT resolves thirdparty dependencies using system packages, prebuilt binaries, and source builds, with platform and compiler awareness built in.
tags:
  - thirdparty
  - packages
  - cmake
  - fetchcontent
---

Managing thirdparty dependencies in a game engine is genuinely awkward: different platforms need different libraries, prebuilt binaries have to match the active compiler's ABI, and building every dependency from source on every developer machine is slow. GPBT handles this through a structured package system with a single consistent API.

## Core concepts

Each thirdparty dependency is described in a package descriptor, a `CMakeLists.txt` placed under your project's `thirdparty/` directory. The descriptor declares where to find the package and under what conditions each source is valid. GPBT resolves it during the configuration phase and creates a `gp::thirdparty::<name>` CMake alias that any module can reference through `gpAddDependency()`.

## Resolution priority

When a package has multiple resolution strategies declared, GPBT tries them in this order:

```text
SYSTEM  ->  BINARY  ->  SOURCE
```

1. **SYSTEM**: Use a package already present on the host (via `find_package()`, an Apple framework, or the Windows SDK). This is zero-download and zero-compile.
2. **BINARY**: Download a prebuilt archive from a URL and create an INTERFACE target from its contents.
3. **SOURCE / GIT**: Download a source archive or clone a Git repository and build the package using `FetchContent_MakeAvailable()`. `gpThirdpartySource()` and `gpThirdpartyGit()` both occupy this slot; only one can be declared per package.

`GPBT_THIRDPARTY_MODE` controls which strategies are attempted (default: `AUTO`). In `AUTO` mode, GPBT uses the first strategy that succeeds.

## Defining a package

All package declarations use the `gpStartThirdparty` / `gpEndThirdparty` pair:

```cmake
gpStartThirdparty("nlohmann-json" VERSION "3.11.3")
  # ... declarations ...
gpEndThirdparty()
```

The `VERSION` argument is used for logging and cache-key disambiguation only. It does not affect resolution behaviour.

### System packages

Use `gpThirdpartySystem()` to declare that a package can be found on the host system. There are three modes.

#### find_package

```cmake
gpStartThirdparty("vulkan" VERSION "any")
  gpThirdpartySystem(
    FIND_PACKAGE Vulkan
    TARGET       Vulkan::Vulkan
  )
  gpThirdpartySource(
    URL    "https://github.com/KhronosGroup/Vulkan-Headers/archive/refs/tags/v1.3.268.tar.gz"
    HASH   "SHA256=..."
    TARGET "Vulkan-Headers::Vulkan-Headers"
  )
gpEndThirdparty()
```

GPBT calls `find_package(Vulkan QUIET)`. If the package is found, `Vulkan::Vulkan` is wrapped inside `gp::thirdparty::vulkan` and no download happens. If not found, GPBT falls through to the SOURCE strategy.

#### Apple frameworks

```cmake
gpStartThirdparty("metal" VERSION "any")
  gpThirdpartyRequiresPlatforms(macOS iOS)
  gpThirdpartySystem(
    FRAMEWORK Metal MetalKit Foundation
  )
gpEndThirdparty()
```

GPBT creates an INTERFACE target that links `-framework Metal -framework MetalKit -framework Foundation`. Apple frameworks are always present on the matching platform, so this resolution never fails.

#### Windows SDK

```cmake
gpStartThirdparty("d3d12" VERSION "sdk")
  gpThirdpartyRequiresPlatforms(Windows)
  gpThirdpartySystem(
    WINDOWS_SDK
    LIBS d3d12 dxgi dxguid d3dcompiler
  )
gpEndThirdparty()
```

GPBT creates an INTERFACE target that links `d3d12.lib`, `dxgi.lib`, and the rest. The MSVC linker always knows where to find them because the Windows SDK library directory is part of the default linker search path.

### Prebuilt binary packages

Use `gpThirdpartyBinary()` to declare a prebuilt archive for a specific platform and compiler combination. Multiple binary slots can be declared; GPBT uses the first one that matches the current configuration.

```cmake
gpStartThirdparty("sdl2" VERSION "2.30.3")
  gpThirdpartyRequiresPlatforms(Windows Linux macOS)
  gpThirdpartyBinary(
    PLATFORMS Windows
    COMPILERS MSVC Clang
    URL  "https://github.com/.../SDL2-devel-2.30.3-VC.zip"
    HASH "SHA256=..."
  )
  gpThirdpartyBinary(
    PLATFORMS Linux
    URL  "https://github.com/.../SDL2-2.30.3-linux-x64.tar.gz"
    HASH "SHA256=..."
  )
  gpThirdpartySource(
    URL    "https://github.com/libsdl-org/SDL/archive/refs/tags/release-2.30.3.tar.gz"
    HASH   "SHA256=..."
    TARGET "SDL2::SDL2"
  )
gpEndThirdparty()
```

Platform tokens: `Windows`, `macOS`, `iOS`, `Android`, `Linux`, `FreeBSD`.
Compiler tokens: `MSVC`, `Clang`, `GCC`.
An empty `PLATFORMS` or `COMPILERS` list matches any value.

#### Binary archive layout convention

Archives downloaded by `gpThirdpartyBinary()` must follow this directory structure:

```text
<archive root>/
  include/          <- public headers
  lib/              <- config-agnostic libraries (.lib / .a / .so / .dylib)
  lib/debug/        <- Debug-only libraries
  lib/release/      <- Development, Profile, and Shipping libraries
  bin/              <- runtime DLLs or shared objects (for install rules only)
```

GPBT detects `lib/debug/` and `lib/release/` subdirectories automatically and uses CMake generator expressions to link the correct set per build configuration:

$$
\text{linked libs} =
\begin{cases}
\text{lib/debug/} & \text{if CONFIG = Debug} \\
\text{lib/release/} & \text{otherwise}
\end{cases}
$$

If neither subdirectory is present, all libraries found directly in `lib/` are linked unconditionally.

### Source packages

Use `gpThirdpartySource()` to declare a source archive. GPBT calls `FetchContent_MakeAvailable()`, which downloads and configures the package as a CMake subdirectory.

```cmake
gpStartThirdparty("nlohmann-json" VERSION "3.11.3")
  gpThirdpartySystem(
    FIND_PACKAGE nlohmann_json
    TARGET       nlohmann_json::nlohmann_json
  )
  gpThirdpartySource(
    URL    "https://github.com/nlohmann/json/archive/refs/tags/v3.11.3.tar.gz"
    HASH   "SHA256=..."
    TARGET "nlohmann_json::nlohmann_json"
  )
  gpThirdpartySetCMakeArgs(
    JSON_BuildTests=OFF
    JSON_Install=OFF
  )
gpEndThirdparty()
```

The `TARGET` argument tells GPBT which CMake target the subproject exports. If omitted, GPBT defaults to `<cleanName>::<cleanName>`. Use `gpThirdpartySetCMakeArgs()` to pass CMake cache variables to the subproject configure step.

:::tip
Always specify a `HASH` for production projects. The hash prevents supply-chain attacks by verifying the downloaded archive before extracting it. Run `cmake -E sha256sum <file>` to compute it.
:::

:::warning
Omitting `HASH` is allowed and will produce a warning, but the archive integrity will not be verified. Only omit it during initial development when you do not yet have a hash to use.
:::

### Git packages

Use `gpThirdpartyGit()` to fetch a package from a Git repository. GPBT clones with `FetchContent_Declare(GIT_REPOSITORY ...)` and then calls `FetchContent_MakeAvailable()` to configure it as a CMake subdirectory.

#### Pinning to a commit hash

A full commit hash gives the strongest reproducibility guarantee. The same 40-character SHA always produces the same source tree, regardless of force-pushes or tag mutations upstream.

```cmake
gpStartThirdparty("fmt" VERSION "10.2.1")
  gpThirdpartySystem(
    FIND_PACKAGE fmt
    TARGET       fmt::fmt
  )
  gpThirdpartyGit(
    REPOSITORY "https://github.com/fmtlib/fmt.git"
    TAG        "e69e5f977d458f2650bb346dadf2ad30c5320281"
    TARGET     "fmt::fmt"
  )
  gpThirdpartySetCMakeArgs(
    FMT_TEST=OFF
    FMT_DOC=OFF
    FMT_INSTALL=OFF
  )
gpEndThirdparty()
```

#### Using a tag with shallow clone

Specifying a tag name with `SHALLOW` downloads only the single commit at the tag tip, skipping all history. This is noticeably faster for large repositories.

```cmake
gpStartThirdparty("fmt" VERSION "10.2.1")
  gpThirdpartyGit(
    REPOSITORY "https://github.com/fmtlib/fmt.git"
    TAG        "v10.2.1"
    SHALLOW
    TARGET     "fmt::fmt"
  )
gpEndThirdparty()
```

:::warning
Do not combine `SHALLOW` with a raw commit hash. Git shallow clones require a named ref (branch or tag) as the starting point. Using a bare commit SHA with `SHALLOW` will fail the clone step.
:::

#### Tracking a branch

Branches are mutable, so they are not recommended for production builds. Prefer a commit hash or a release tag. If you do track a branch (for example during active upstream development), omit `SHALLOW` so CMake can resolve the branch to a specific commit:

```cmake
gpStartThirdparty("my-lib" VERSION "dev")
  gpThirdpartyGit(
    REPOSITORY "https://github.com/example/my-lib.git"
    TAG        "main"
    TARGET     "mylib::mylib"
  )
gpEndThirdparty()
```

### Applying a patch

Both `gpThirdpartyGit()` and `gpThirdpartySource()` accept an optional `PATCH_COMMAND` argument. The command runs once in the source directory, immediately after the initial checkout or extraction. Subsequent reconfigures reuse the cached source tree and do not reapply the patch.

```cmake
gpStartThirdparty("zlib" VERSION "1.3.1")
  gpThirdpartyGit(
    REPOSITORY   "https://github.com/madler/zlib.git"
    TAG          "v1.3.1"
    SHALLOW
    TARGET       "zlib"
    PATCH_COMMAND git apply ${CMAKE_CURRENT_LIST_DIR}/zlib-cmake-fix.patch
  )
gpEndThirdparty()
```

The same syntax works for `gpThirdpartySource()`:

```cmake
gpStartThirdparty("somelib" VERSION "1.0.0")
  gpThirdpartySource(
    URL          "https://example.com/somelib-1.0.0.tar.gz"
    HASH         "SHA256=..."
    PATCH_COMMAND git apply ${CMAKE_CURRENT_LIST_DIR}/somelib-fix.patch
  )
gpEndThirdparty()
```

`PATCH_COMMAND` accepts any sequence of command tokens, not just `git apply`. Any executable available in the build environment works:

```cmake
PATCH_COMMAND python ${CMAKE_CURRENT_LIST_DIR}/fix_cmakelists.py
```

:::tip
To force reapplication of a patch after modifying it, delete the FetchContent stamp directory at `<build>/_deps/<package-name>-subbuild/` and reconfigure.
:::

## Platform and compiler gating

Use `gpThirdpartyRequiresPlatforms()` and `gpThirdpartyRequiresCompilers()` to restrict a package to specific environments. Packages that do not match are silently skipped.

```cmake
gpStartThirdparty("d3d12" VERSION "sdk")
  gpThirdpartyRequiresPlatforms(Windows)          # skip on Linux, macOS, etc.
  gpThirdpartyRequiresCompilers(MSVC Clang)        # skip on GCC
  gpThirdpartySystem(WINDOWS_SDK LIBS d3d12 dxgi)
gpEndThirdparty()
```

This means it is safe to reference `gp::thirdparty::d3d12` unconditionally in a module's Windows dependency list, knowing the target simply will not exist on other platforms.

:::note
If a target named `gp::thirdparty::d3d12` does not exist on a given platform because the package was skipped, any `gpAddDependency()` reference to it in a module that does get configured on that platform will cause a CMake error. Use `if(WIN32)` guards in your module's `CMakeLists.txt` when a dependency is strictly platform-specific.
:::

## Ordering between packages

Packages resolve in registration order, which follows the alphabetical directory scan. When an upstream subproject looks for a sibling's target while it configures (for example, fastgltf checks `if(TARGET simdjson::simdjson)`), declare that dependency so the sibling resolves first:

```cmake
gpStartThirdparty("fastgltf" VERSION "1.0.2")
  gpThirdpartyDependsOn(simdjson simdutf)
  # ...
gpEndThirdparty()
```

Configuration stops with an error if a name is not a registered package or if the dependencies form a cycle. A dependency must be enabled on every platform its dependent supports.

## Consuming a thirdparty package

Once resolved, every thirdparty package is exposed through a consistent GPBT-managed alias:

```cmake
gp::thirdparty::<name>
```

where `<name>` is the `snake_case` form of the package name (`nlohmann-json` becomes `nlohmann_json`, `imgui` stays `imgui`). Consuming modules never need to know whether a package came from `SYSTEM`, `BINARY`, an upstream CMake subproject, or GPBT-managed source compilation:

```cmake
gpStartModule("editor")
  gpAddDependency(PRIVATE gp::thirdparty::nlohmann_json)
  gpAddDependency(PRIVATE gp::thirdparty::imgui)
gpEndModule()
```

## Upstream CMake targets vs. GPBT-managed targets

When resolving a `SOURCE` or `GIT` package, GPBT supports two integration paths and always exposes the result as `gp::thirdparty::<name>`:

1. **Upstream CMake target wrapping (automatic):** If the package does not declare manual sources, include directories, or a library type (or if an explicit `TARGET` is passed to `gpThirdpartySource()` / `gpThirdpartyGit()`), GPBT configures the subproject via `FetchContent_MakeAvailable()` and wraps the upstream target in an `INTERFACE` target under `gp::thirdparty::<name>`. All transitive include directories, compile definitions, and link requirements from the upstream target are preserved, and sources are never compiled twice.
2. **GPBT-managed target generation (manual source integration):** Some C/C++ libraries (such as Dear ImGui, stb, or custom C libraries) do not provide an official `CMakeLists.txt` or do not export a usable CMake target. When you declare `gpThirdpartySetSources()`, `gpThirdpartySetSourcesByPlatform()`, `gpThirdpartySetIncludeDirectories()`, or `gpThirdpartySetLibraryType()` without an upstream `TARGET`, GPBT populates the source tree without invoking `add_subdirectory()` and generates the `gp::thirdparty::<name>` target directly.

:::note
If you specify both an upstream `TARGET` and manual source declarations, GPBT checks whether the upstream target exists after `FetchContent_MakeAvailable()`. If it exists, GPBT wraps the upstream target and skips manual source compilation to avoid duplicate compilation; if it does not exist, GPBT falls back to generating the managed target.
:::

### Complete source-only example: Dear ImGui

Dear ImGui does not ship an official CMake build system. The descriptor below downloads the docking archive, compiles only the core library as a static library, and exposes `gp::thirdparty::imgui`:

```cmake
include(gp-build-tool)

gpStartThirdparty("imgui" VERSION "1.93.1")
  gpThirdpartySource(
    URL  "https://github.com/ocornut/imgui/archive/refs/tags/v1.93.1-docking.tar.gz"
    HASH "SHA256=055a0b9023905e7ad9c0852706a7b19ca4cc8a34e56f4b25732edb9d8efda961"
  )

  gpThirdpartySetLibraryType(STATIC)

  gpThirdpartySetSources(
    imgui.cpp
    imgui_draw.cpp
    imgui_tables.cpp
    imgui_widgets.cpp
  )

  gpThirdpartySetIncludeDirectories(".")
gpEndThirdparty()
```

Consuming it in a module requires no special handling:

```cmake
gpStartModule("editor")
  gpAddDependency(PRIVATE gp::thirdparty::imgui)
gpEndModule()
```

### Header-only source package without CMake

For a header-only library with no `CMakeLists.txt`, declare only its include directories. When no sources are declared, GPBT defaults the library type to `INTERFACE`:

```cmake
gpStartThirdparty("stb" VERSION "2024.1")
  gpThirdpartyGit(
    REPOSITORY "https://github.com/nothings/stb.git"
    TAG        "5c205738c191bcb0abc65c4febfa9bd25ff35234"
  )
  gpThirdpartySetIncludeDirectories(".")
gpEndThirdparty()
```

### Configuration utilities for GPBT-managed targets

All utilities below are called inside a `gpStartThirdparty()` / `gpEndThirdparty()` block. Repeated calls accumulate entries and ignore duplicates (except compile options, where flag ordering and pairs are preserved).

#### `gpThirdpartySetSources(...)`

Declares source files to compile as part of the generated target. Relative paths are resolved against the downloaded thirdparty source directory; absolute paths and CMake generator expressions are preserved. Non-generator-expression files are validated to exist at configuration time.

```cmake
gpThirdpartySetSources(
  imgui.cpp
  imgui_draw.cpp
  imgui_tables.cpp
  imgui_widgets.cpp
)
```

#### `gpThirdpartySetSourcesByPlatform(...)`

Declares platform-specific source files keyed by GP platform tokens (`Windows`, `macOS`, `iOS`, `Android`, `Linux`, `FreeBSD`). Only the sources matching the active `GPBT_CURRENT_PLATFORM` are compiled.

```cmake
gpThirdpartySetSourcesByPlatform(
  Windows
    src/platform_win32.cpp
  Linux
    src/platform_linux.cpp
  macOS
    src/platform_macos.mm
)
```

#### `gpThirdpartySetIncludeDirectories(...)`

Declares include directories exposed by the target. Relative paths are resolved against the thirdparty source directory; absolute paths and generator expressions are supported. Include directories are attached with `SYSTEM` semantics so thirdparty headers do not trigger strict warnings in consuming modules.

Optional `PUBLIC`, `PRIVATE`, and `INTERFACE` keywords are supported (default: `PUBLIC`, mapped to `INTERFACE` on `INTERFACE` targets):

```cmake
gpThirdpartySetIncludeDirectories(
  "."
  "include"
  PRIVATE
    "src/internal"
)
```

#### `gpThirdpartySetLibraryType(<type>)`

Controls the CMake target type created by GPBT when generating a managed target.

| Type | Behavior & Implications |
| --- | --- |
| `STATIC` | Compiled into a static archive (`.lib` / `.a`). **Default when sources are declared.** Safest cross-platform option for libraries that lack `__declspec(dllexport)` annotations on Windows. |
| `SHARED` | Compiled into a shared library (`.dll` / `.so` / `.dylib`). On Windows, GPBT automatically enables `WINDOWS_EXPORT_ALL_SYMBOLS` so import libraries are generated even without explicit export macros. |
| `MODULE` | Compiled into a dynamically loadable plugin/module. Cannot be linked via `target_link_libraries()` (consume as a `DYNAMIC` dependency or locate via `$<TARGET_FILE:gp::thirdparty::<name>>`). |
| `OBJECT` | Compiled into object files without archiving. Consuming `gp::thirdparty::<name>` via `gpAddDependency()` propagates both usage requirements and compiled object files into the consumer. Ensure `POSITION_INDEPENDENT_CODE` is `ON` when linking into shared libraries on Unix. |
| `INTERFACE` | Header-only target with no compiled sources. **Default when no sources are declared.** Combining `INTERFACE` with `gpThirdpartySetSources()` is a configuration error. |

#### `gpThirdpartySetCompileDefinitions(...)`

Declares preprocessor definitions on the target. Optional `PUBLIC`, `PRIVATE`, and `INTERFACE` keywords are supported (default: `PUBLIC`).

```cmake
gpThirdpartySetCompileDefinitions(
  IMGUI_DISABLE_OBSOLETE_FUNCTIONS
  IMGUI_USE_WCHAR32
)
```

#### `gpThirdpartySetCompileOptions(...)`

Declares compiler flags for the target. Optional `PUBLIC`, `PRIVATE`, and `INTERFACE` keywords are supported. **Defaults to `PRIVATE`** so thirdparty-specific compiler flags do not leak into consuming modules.

```cmake
gpThirdpartySetCompileOptions(
  PRIVATE
    $<$<CXX_COMPILER_ID:MSVC>:/W4>
    $<$<NOT:$<CXX_COMPILER_ID:MSVC>>:-Wall>
)
```

#### `gpThirdpartySetLinkLibraries(...)`

Declares additional libraries or targets required by the thirdparty target. Optional `PUBLIC`, `PRIVATE`, and `INTERFACE` keywords are supported (default: `PUBLIC`).

```cmake
gpThirdpartySetLinkLibraries(
  PRIVATE
    Threads::Threads
)
```

#### `gpThirdpartySetCompileFeatures(...)`

Declares required CMake compile features (such as `cxx_std_17` or `c_std_11`). Optional `PUBLIC`, `PRIVATE`, and `INTERFACE` keywords are supported (default: `PUBLIC`).

```cmake
gpThirdpartySetCompileFeatures(
  cxx_std_17
)
```

#### `gpThirdpartySetPositionIndependentCode(<ON|OFF>)`

Explicitly sets the `POSITION_INDEPENDENT_CODE` property on a GPBT-managed compiled target. Useful when static or object thirdparty libraries are linked into shared engine modules.

```cmake
gpThirdpartySetPositionIndependentCode(ON)
```

## Fast reconfiguration

`GPBT_THIRDPARTY_UPDATES_DISCONNECTED` defaults to `ON`. This sets `FETCHCONTENT_UPDATES_DISCONNECTED`, which tells CMake to skip network checks for packages already downloaded. Subsequent configure runs finish in seconds instead of making HTTP requests for every registered package.

Disable it only when you want to explicitly check for updates:

```bash
cmake -S . -B build -DGPBT_THIRDPARTY_UPDATES_DISCONNECTED=OFF
```

## Overriding the resolution mode

The global mode can be overridden on the command line or on a per-package basis:

```bash
# Force all packages to build from source
cmake -S . -B build -DGPBT_THIRDPARTY_MODE=SOURCE
```

```cmake
# Force one specific package to build from source
gpStartThirdparty("physx" VERSION "5.3")
  gpSetThirdpartyMode(SOURCE)
  gpThirdpartySource(
    URL    "https://github.com/NVIDIA-Omniverse/PhysX/archive/refs/tags/106.1-physx-5.3.tar.gz"
    HASH   "SHA256=..."
    TARGET "PhysX::PhysX"
  )
gpEndThirdparty()
```

| Mode | Behaviour |
| --- | --- |
| `AUTO` | SYSTEM first, then BINARY, then SOURCE. Uses the first that succeeds. |
| `BINARY` | Only BINARY. Fatal error if no binary matches the current platform and compiler. |
| `SOURCE` | Only SOURCE. |

Apple frameworks and Windows SDK libraries exist only on the system, so every mode uses them.

## Download cache

Archives declared with a `HASH` are downloaded once and shared by every build directory. Git repositories and archives without a hash are downloaded for each build directory. Change the location with `GPBT_THIRDPARTY_CACHE_DIR`.
