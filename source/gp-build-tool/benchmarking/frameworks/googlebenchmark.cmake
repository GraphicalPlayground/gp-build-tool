# Copyright (c) - Graphical Playground. All rights reserved.
# For more information, see https://graphical-playground.com/legal
# mailto:support AT graphical-playground DOT com

include_guard(GLOBAL)

# @brief Register the built-in Google Benchmark 1.10.0 source package into the thirdparty system.
# @remarks Links benchmark::benchmark_main, a static library: it supplies main() only when neither the benchmark
#          sources nor their DEPENDENCIES define one.
#          Hash computed from:
#            https://github.com/google/benchmark/archive/refs/tags/v1.10.0.tar.gz
function(gpbt_registerGoogleBenchmarkFramework)
  gpbt_log(INFO "Benchmarking: registering built-in Google Benchmark 1.10.0")

  gpbt_startThirdparty("googlebenchmark" VERSION "1.10.0")
    gpbt_thirdpartySource(
      URL    "https://github.com/google/benchmark/archive/refs/tags/v1.10.0.tar.gz"
      HASH   "SHA256=acc5c7c0fbed855c4aaa2d7c3c36fb82b0c15c28f4e151e3f679c2fc0aa404af"
      TARGET "benchmark::benchmark_main"
    )
    gpbt_thirdpartySetCMakeArgs(
      BENCHMARK_ENABLE_TESTING=OFF
      BENCHMARK_ENABLE_GTEST_TESTS=OFF
      BENCHMARK_ENABLE_WERROR=OFF
      BENCHMARK_ENABLE_INSTALL=OFF
      BENCHMARK_INSTALL_DOCS=OFF
      BENCHMARK_INSTALL_TOOLS=OFF
    )
    # Also forces a static build, see gpbt_thirdpartyDisableStrictWarnings().
    gpbt_thirdpartyDisableStrictWarnings()
  gpbt_endThirdparty()
endfunction()
