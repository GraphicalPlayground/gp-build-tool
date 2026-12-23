// Copyright (c) - Graphical Playground. All rights reserved.
// For more information, see https://graphical-playground.com/legal
// mailto:support AT graphical-playground DOT com

// Demonstrates how to write benchmarks for a GPBT module.
//
// This file is auto-discovered because it lives in the benchmarks/ subdirectory next to
// the module's CMakeLists.txt, which calls gpEnableBenchmarks().
//
// Build and run:
//   cmake --preset benchmark
//   cmake --build --preset benchmark --target gp_all_benchmarks
//   binaries/bin/Shipping/gp-core-benchmarks

#include <benchmark/benchmark.h>
#include <cstddef>
#include <cstdint>
#include <numeric>
#include <vector>

// ---------------------------------------------------------------------------
// Placeholder, replace with real benchmarks against <Public.hpp>.
// ---------------------------------------------------------------------------

static void sumIntegers(benchmark::State& state)
{
    std::vector<std::uint32_t> values(static_cast<std::size_t>(state.range(0)));
    std::iota(values.begin(), values.end(), 0u);

    for (auto _: state)
    {
        // Without DoNotOptimize the compiler may remove the unused result, and the loop with it.
        benchmark::DoNotOptimize(std::accumulate(values.begin(), values.end(), 0u));
    }

    state.SetItemsProcessed(state.iterations() * state.range(0));
}

// From data that fits in the L1 cache to data that does not fit in L2.
BENCHMARK(sumIntegers)->RangeMultiplier(8)->Range(1 << 10, 1 << 20);
static void failing(benchmark::State& state) { state.SkipWithError("broken"); for (auto _: state) {} }
BENCHMARK(failing);
int main(int argc, char** argv)
{
    benchmark::Initialize(&argc, argv);
    benchmark::AddCustomContext("own_main", "yes");
    benchmark::RunSpecifiedBenchmarks();
    return 0;
}
