---
sidebar_position: 3
title: Targets
description: How to declare modules, executables, and plugins using the GPBT target API.
tags:
  - targets
  - modules
  - executables
  - cmake
---

A GPBT target is a named compilation unit: a library, an executable, or a plugin. Each target is declared in its own `CMakeLists.txt` file using the `gpStart*` / `gpEnd*` pair.

## Target types

| Type | CMake output | Macro |
| --- | --- | --- |
| Module | Library (shared or static) | `gpStartModule()` |
| Executable | Executable binary | `gpStartExecutable()` |
| Plugin | Runtime-loaded module | `gpStartPlugin()` |

All three types use the same inner API for declaring sources, dependencies, compile flags, and other properties.

## Declaring a module

```cmake
include(gp-build-tool)

gpStartModule("renderer/core")
  gpAddDependency(PUBLIC rhi/base)
gpEndModule()
```

`gpStartModule()` is equivalent to `gpStartTarget("module" ...)`. `gpEndModule()` closes the definition.

## Declaring an executable

```cmake
include(gp-build-tool)

gpStartExecutable("editor")
  gpAddDependency(PUBLIC core)
gpEndExecutable()
```

## Declaring a plugin

Plugins are loaded at runtime via `dlopen()` or `LoadLibrary()`. Declare them with `gpStartPlugin()`:

```cmake
include(gp-build-tool)

gpStartPlugin("renderer/rhi-d3d12")
  gpAddDependency(PUBLIC rhi/base)
gpEndPlugin()
```

:::note
Plugin support is reserved for a future release. `gpStartPlugin()` currently registers the target but does not yet apply any special runtime-loading behaviour beyond what a regular shared library provides.
:::

## Target naming

Target names support a `/` separator to express module hierarchy:

```cmake
gpStartModule("rhi/base")    # hierarchy: rhi layer, base interface
gpStartModule("rhi/d3d12")   # hierarchy: rhi layer, D3D12 implementation
```

The `/` is converted to an internal clean name. The resulting CMake targets and aliases use underscores:

| Declared name | CMake alias |
| --- | --- |
| `core` | `gp::core` |
| `rhi/base` | `gp::rhi_base` |
| `rhi/d3d12` | `gp::rhi_d3d12` |

## Exported symbols

Mark what a shared module exports with an API macro. GPBT defines `GP_<NAME>_EXPORTS` while it compiles the module:

```cpp
#if GP_IS_MONOLITHIC
    #define GP_CORE_API
#elif defined(_WIN32)
    #if defined(GP_CORE_EXPORTS)
        #define GP_CORE_API __declspec(dllexport)
    #else
        #define GP_CORE_API __declspec(dllimport)
    #endif
#else
    #define GP_CORE_API __attribute__((visibility("default")))
#endif
```

On Linux and macOS, unmarked symbols are always hidden. On Windows they are exported too by default, which hides missing macros. Set `GPBT_WINDOWS_EXPORT_ALL_SYMBOLS=OFF` to export only marked symbols there as well.

:::warning
Before you turn it off, check that each executable, tests included, defines the same `operator new` and `operator delete` as the modules it links. Automatic export can provide them by accident, and without it memory is allocated and freed by different allocators.
:::

With the option off, a module that exports nothing has no import library, so other modules cannot link it. Mark at least one symbol, or make it static with `gpSetStatic()`.

## Output names

The output binary name follows a kebab-case convention: `gp-rhi-d3d12`.

## Target location

Each target's `CMakeLists.txt` must sit in the same directory as the target's source files. GPBT uses that location to find source files via the `public/`, `internal/`, and `private/` subdirectory convention described in [Sources](./Sources.md).

## The generic form

`gpStartModule`, `gpStartExecutable`, and `gpStartPlugin` are all sugar over `gpStartTarget`:

```cmake
gpStartTarget("module" "my/module")
  # ...
gpEndTarget()
```

Use the type-specific macros in practice. `gpStartTarget` is available for completeness but the specialised forms are clearer.
