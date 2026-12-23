---
sidebar_position: 6
title: Benchmarks
description: Per-target benchmark executables in GPBT, compiled with the module's own flags, with Google Benchmark and CTest smoke tests.
tags:
  - benchmarks
  - performance
  - google benchmark
---

Call `gpEnableBenchmarks()` inside a target block. GPBT finds your benchmark sources, compiles them into an executable with the same flags as the module, and links it against the module and the benchmark framework.

Benchmarks are off by default: `gpEnableBenchmarks()` generates nothing until `GPBT_BENCHMARK_FRAMEWORK` is set.

## Quick start

```cmake
gpStartModule("runtime/core")
  gpEnableBenchmarks()
gpEndModule()
```

Put the sources in a `benchmarks/` subdirectory next to the target's `CMakeLists.txt`. Every `.cpp`, `.cxx`, `.cc`, and `.c` file is picked up.

```cpp
#include <benchmark/benchmark.h>

static void sumIntegers(benchmark::State& state)
{
    std::vector<std::uint32_t> values(static_cast<std::size_t>(state.range(0)), 1u);
    for (auto _: state)
    {
        benchmark::DoNotOptimize(std::accumulate(values.begin(), values.end(), 0u));
    }
    state.SetItemsProcessed(state.iterations() * state.range(0));
}
BENCHMARK(sumIntegers)->RangeMultiplier(8)->Range(1 << 10, 1 << 20);
```

Configure, build, and run:

```bash
cmake -S . -B build/benchmark -G Ninja \
  -DCMAKE_BUILD_TYPE=Shipping \
  -DGPBT_BENCHMARK_FRAMEWORK=GOOGLEBENCHMARK \
  -DGPBT_PER_CONFIG_OUTPUT_DIRECTORIES=ON

cmake --build build/benchmark --target gp_all_benchmarks
binaries/bin/Shipping/gp-runtime-core-benchmarks
```

## Options

```cmake
gpEnableBenchmarks([FRAMEWORK <GOOGLEBENCHMARK|CUSTOM>] [WHITEBOX] [DEPENDENCIES <target>...])
```

| Option | Effect |
| --- | --- |
| `FRAMEWORK` | Overrides `GPBT_BENCHMARK_FRAMEWORK` for this target. |
| `WHITEBOX` | Adds the module's `internal/` and `private/` include directories, and its INTERNAL and PRIVATE dependencies. |
| `DEPENDENCIES` | Links extra modules or targets into the benchmark executable only, never into the module. |

| `GPBT_BENCHMARK_FRAMEWORK` | Behaviour |
| --- | --- |
| `NONE` | Nothing is generated and no framework is fetched. This is the default. |
| `GOOGLEBENCHMARK` | Google Benchmark 1.10.0 is fetched and built from source as a static library. |
| `CUSTOM` | Links the target named by `GPBT_BENCHMARK_FRAMEWORK_CUSTOM_TARGET`. No smoke test is created. |

To use another version of Google Benchmark, declare your own `gpStartThirdparty("googlebenchmark")` package, with `TARGET "benchmark::benchmark_main"`.

You do not need to write `main()`. If your sources or a `DEPENDENCIES` library define one, it is used instead: a shared harness can add context to the report or register a memory manager.

## What GPBT generates

For `gpStartModule("runtime/core")` with `gpEnableBenchmarks()`:

| Property | Value |
| --- | --- |
| CMake target | `gp_runtime_core_benchmarks` |
| Output binary | `gp-runtime-core-benchmarks` |
| IDE folder | `benchmarks/modules` |
| CTest test | `gp_runtime_core_benchmarks_smoke` |
| Builds every benchmark | `gp_all_benchmarks` |

## Why the flags match the module

Templates and inline functions are compiled into the benchmark, not into the module. With other flags, you would measure code that the engine never runs. The executable therefore receives all compile options, compile definitions, and link options of the module, including its INTERNAL and PRIVATE ones and its strict warnings.

## Rejected builds

Configuration fails when benchmarks are enabled in a `Debug` build or with a sanitizer, because the timings would mean nothing. Multi-configuration generators choose the configuration at build time, so GPBT cannot reject `Debug` there.

## Separate output directories

Single-configuration generators such as Ninja write every configuration to `binaries/bin`. If two build directories share it, each overwrites the other's libraries, and a `Shipping` benchmark can load a `Development` module without any error.

Set `GPBT_PER_CONFIG_OUTPUT_DIRECTORIES=ON` to write to `binaries/bin/<config>` and `binaries/lib/<config>` instead. GPBT logs a warning when benchmarks are enabled without it. Also use one build directory per configuration.

## Smoke tests

CTest runs one iteration of each benchmark, to check that it still works. The test fails if the executable fails or if a benchmark calls `SkipWithError()`. It does not measure anything.

```bash
ctest --test-dir build/benchmark -L benchmark --output-on-failure
```

## Comparing two versions

A single run proves nothing: clock speed, temperature, and other processes change the result. Repeat the measurement, mix the order, and save it:

```bash
gp-runtime-core-benchmarks \
  --benchmark_repetitions=10 \
  --benchmark_enable_random_interleaving=true \
  --benchmark_out=before.json --benchmark_out_format=json
```

Then compare the two files with `tools/compare.py` from the Google Benchmark sources, which also reports whether the difference is statistically significant:

```bash
python compare.py benchmarks before.json after.json
```

Compare results from the same machine only. Shared CI runners are too noisy for timings: use them for the smoke tests.
