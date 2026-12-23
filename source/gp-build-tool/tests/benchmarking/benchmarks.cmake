# Copyright (c) - Graphical Playground. All rights reserved.
# For more information, see https://graphical-playground.com/legal
# mailto:support AT graphical-playground DOT com

include(gp-build-tool/tests/asserts)
include(gp-build-tool/targets/api/build-tool)
include(gp-build-tool/targets/api/compile-options)
include(gp-build-tool/targets/api/link-options)
include(gp-build-tool/targets/api/options)
include(gp-build-tool/targets/default)
include(gp-build-tool/benchmarking/core)

# Module of the example project: it has sources in benchmarks/.
cmake_path(SET _exampleCore NORMALIZE "${CMAKE_CURRENT_LIST_DIR}/../../../../examples/engine/source/runtime/core")

# @brief Take a module through both phases, so that its CMake targets really exist.
# @param[in] name Module name; must be unique in the test suite, CMake targets cannot be removed.
# @param[in] location Directory of the module.
# @param[in] ... Arguments forwarded to gpEnableBenchmarks().
function(gpbt_testConfigureBenchmarkModule name location)
  gpbt_startBuildTool()
  foreach(_phase IN ITEMS REGISTRATION CONFIGURATION)
    gpbt_setProperty(GPBT_CURRENT_PHASE "${_phase}")
    gpbt_startTarget("module" "${name}" "${location}")
    gpAddCompileOption(PRIVATE "-DBENCH_TEST_PRIVATE_OPTION")
    gpAddCompileOption(INTERNAL "-DBENCH_TEST_INTERNAL_OPTION")
    gpAddLinkOption(PRIVATE "-LBENCH_TEST_LINK_OPTION")
    gpEnableBenchmarks(${ARGN})
    gpbt_endTarget()
  endforeach()
  gpbt_testResetBuildTool()
endfunction()

# @brief Assert that every item of a list is present in a target property.
function(gpbt_testAssertTargetContains target property expected description)
  get_target_property(_actual "${target}" "${property}")
  set(_missing "")
  foreach(_item IN LISTS expected)
    if(NOT "${_item}" IN_LIST _actual)
      list(APPEND _missing "${_item}")
    endif()
  endforeach()
  gpbt_assertEqual("${_missing}" "" "${description}")
endfunction()

# gpEnableBenchmarks()

gpbt_startTestSection("Benchmarks: disabled by default")
  gpbt_startBuildTool()
  gpbt_startTarget("module" "bench_default" "${CMAKE_CURRENT_LIST_DIR}")
  gpbt_endTarget()
  gpbt_testGetTargetProperty("bench_default" _targetEnableBenchmarks _val)
  gpbt_assertEqual("${_val}" "FALSE" "Benchmarks should be off unless the target opts in")

  set(GPBT_BENCHMARK_FRAMEWORK "GOOGLEBENCHMARK")
  gpbt_getBenchmarkFramework("bench_default" _val)
  gpbt_assertEqual("${_val}" "NONE" "A target that did not opt in should resolve to NONE")
  unset(GPBT_BENCHMARK_FRAMEWORK)
  gpbt_testResetBuildTool()
gpbt_endTestSection()

gpbt_startTestSection("Benchmarks: gpEnableBenchmarks stores its options")
  gpbt_startBuildTool()
  gpbt_startTarget("module" "bench_options" "${CMAKE_CURRENT_LIST_DIR}")
  gpEnableBenchmarks(WHITEBOX FRAMEWORK custom DEPENDENCIES harness data)
  gpbt_endTarget()
  gpbt_testGetTargetProperty("bench_options" _targetEnableBenchmarks _val)
  gpbt_assertEqual("${_val}" "TRUE" "Benchmarks should be enabled")
  gpbt_testGetTargetProperty("bench_options" _targetBenchmarkFramework _val)
  gpbt_assertEqual("${_val}" "CUSTOM" "FRAMEWORK should be stored in upper case")
  gpbt_testGetTargetProperty("bench_options" _targetBenchmarksWhitebox _val)
  gpbt_assertEqual("${_val}" "TRUE" "WHITEBOX should be stored")
  gpbt_testGetTargetProperty("bench_options" _targetBenchmarkDependencies _val)
  gpbt_assertEqual("${_val}" "harness;data" "DEPENDENCIES should be stored")
  gpbt_testResetBuildTool()
gpbt_endTestSection()

gpbt_startTestSection("Benchmarks: the per-target framework wins over the global one")
  gpbt_startBuildTool()
  gpbt_startTarget("module" "bench_global" "${CMAKE_CURRENT_LIST_DIR}")
  gpEnableBenchmarks()
  gpbt_endTarget()
  gpbt_startTarget("module" "bench_override" "${CMAKE_CURRENT_LIST_DIR}")
  gpEnableBenchmarks(FRAMEWORK CUSTOM)
  gpbt_endTarget()

  gpbt_getBenchmarkFramework("bench_global" _val)
  gpbt_assertEqual("${_val}" "NONE" "The global default should be NONE")
  set(GPBT_BENCHMARK_FRAMEWORK "GOOGLEBENCHMARK")
  gpbt_getBenchmarkFramework("bench_global" _val)
  gpbt_assertEqual("${_val}" "GOOGLEBENCHMARK" "A target without FRAMEWORK should use the global one")
  gpbt_getBenchmarkFramework("bench_override" _val)
  gpbt_assertEqual("${_val}" "CUSTOM" "FRAMEWORK should override the global one")
  unset(GPBT_BENCHMARK_FRAMEWORK)
  gpbt_testResetBuildTool()
gpbt_endTestSection()

# Build validation

gpbt_startTestSection("Benchmarks: unsuitable builds are detected")
  # Local variables shadow the cache for the duration of this function only.
  function(gpbt_testBenchmarkBuild buildType sanitizer expectSuitable description)
    set(CMAKE_BUILD_TYPE "${buildType}")
    foreach(_name IN ITEMS ADDRESS THREAD MEMORY UNDEFINED_BEHAVIOR)
      set(GPBT_SANITIZER_${_name} OFF)
    endforeach()
    if(sanitizer)
      set(GPBT_SANITIZER_${sanitizer} ON)
    endif()
    gpbt_getBenchmarkBuildError(_error)
    if(_error)
      gpbt_assertFalse("${expectSuitable}" "${description}")
    else()
      gpbt_assertTrue("${expectSuitable}" "${description}")
    endif()
  endfunction()

  get_property(_isMultiConfig GLOBAL PROPERTY GENERATOR_IS_MULTI_CONFIG)
  if(NOT _isMultiConfig)
    gpbt_testBenchmarkBuild("Debug" "" FALSE "Debug should be rejected")
  endif()
  gpbt_testBenchmarkBuild("Development" "" TRUE "Development should be accepted")
  gpbt_testBenchmarkBuild("Profile" "" TRUE "Profile should be accepted")
  gpbt_testBenchmarkBuild("Shipping" "" TRUE "Shipping should be accepted")
  gpbt_testBenchmarkBuild("Profile" "ADDRESS" FALSE "AddressSanitizer should be rejected")
  gpbt_testBenchmarkBuild("Profile" "THREAD" FALSE "ThreadSanitizer should be rejected")
  gpbt_testBenchmarkBuild("Profile" "MEMORY" FALSE "MemorySanitizer should be rejected")
  gpbt_testBenchmarkBuild("Profile" "UNDEFINED_BEHAVIOR" FALSE "UndefinedBehaviorSanitizer should be rejected")
gpbt_endTestSection()

# Target generation

gpbt_startTestSection("Benchmarks: nothing is generated without a framework or without sources")
  gpbt_testConfigureBenchmarkModule("bench_none" "${_exampleCore}")
  if(TARGET gp_bench_none_benchmarks)
    gpbt_assertFail("Framework NONE should not create a target")
  else()
    gpbt_assertSuccess("Framework NONE should not create a target")
  endif()

  gpbt_testConfigureBenchmarkModule("bench_empty" "${_exampleCore}/tests" FRAMEWORK CUSTOM)
  if(TARGET gp_bench_empty_benchmarks)
    gpbt_assertFail("A module without benchmarks/ should not create a target")
  else()
    gpbt_assertSuccess("A module without benchmarks/ should not create a target")
  endif()
gpbt_endTestSection()

gpbt_startTestSection("Benchmarks: the executable is compiled like its module")
  add_library(gpbt_mock_benchmark_framework INTERFACE)
  add_library(gpbt_mock_benchmark_harness INTERFACE)
  set(GPBT_BENCHMARK_FRAMEWORK_CUSTOM_TARGET "gpbt_mock_benchmark_framework")
  gpbt_testConfigureBenchmarkModule("bench_flags" "${_exampleCore}"
    FRAMEWORK CUSTOM DEPENDENCIES gpbt_mock_benchmark_harness)
  unset(GPBT_BENCHMARK_FRAMEWORK_CUSTOM_TARGET)

  foreach(_property IN ITEMS COMPILE_OPTIONS COMPILE_DEFINITIONS LINK_OPTIONS)
    get_target_property(_expected gp_bench_flags "${_property}")
    gpbt_assertNotEqual("${_expected}" "_expected-NOTFOUND" "The module should have ${_property}")
    gpbt_testAssertTargetContains(gp_bench_flags_benchmarks "${_property}" "${_expected}"
      "The benchmark should have every ${_property} of the module")
  endforeach()
  gpbt_testAssertTargetContains(gp_bench_flags_benchmarks COMPILE_OPTIONS
    "-DBENCH_TEST_PRIVATE_OPTION;-DBENCH_TEST_INTERNAL_OPTION" "Options added by the module should be inherited")

  get_target_property(_val gp_bench_flags_benchmarks LINK_LIBRARIES)
  gpbt_assertEqual("${_val}" "gp_bench_flags;gpbt_mock_benchmark_harness;gpbt_mock_benchmark_framework"
    "DEPENDENCIES should be linked before the framework")
  get_target_property(_val gp_bench_flags_benchmarks OUTPUT_NAME)
  gpbt_assertEqual("${_val}" "gp-bench-flags-benchmarks" "The binary name should be kebab-case")
  get_target_property(_val gp_bench_flags_benchmarks INCLUDE_DIRECTORIES)
  gpbt_assertEqual("${_val}" "_val-NOTFOUND" "Private headers should stay hidden without WHITEBOX")
gpbt_endTestSection()

gpbt_startTestSection("Benchmarks: WHITEBOX exposes private headers, Google Benchmark adds a smoke test")
  # Stands in for the real package, which would need the network.
  add_library(gp_thirdparty_googlebenchmark INTERFACE)
  gpbt_testConfigureBenchmarkModule("bench_whitebox" "${_exampleCore}" FRAMEWORK GOOGLEBENCHMARK WHITEBOX)

  gpbt_testAssertTargetContains(gp_bench_whitebox_benchmarks INCLUDE_DIRECTORIES
    "${_exampleCore}/internal;${_exampleCore}/private" "WHITEBOX should add the internal and private directories")
  get_test_property(gp_bench_whitebox_benchmarks_smoke LABELS _val)
  gpbt_assertEqual("${_val}" "benchmark" "The smoke test should exist and be labelled")
  get_target_property(_val gp_all_benchmarks MANUALLY_ADDED_DEPENDENCIES)
  gpbt_assertEqual("${_val}" "gp_bench_flags_benchmarks;gp_bench_whitebox_benchmarks"
    "gp_all_benchmarks should build every benchmark executable")
gpbt_endTestSection()

# Output directories

gpbt_startTestSection("Policy: GPBT_PER_CONFIG_OUTPUT_DIRECTORIES separates configurations")
  function(gpbt_testOutputDirectories perConfig expectedSuffix description)
    set(GPBT_PER_CONFIG_OUTPUT_DIRECTORIES "${perConfig}")
    set(CMAKE_CONFIGURATION_TYPES "")
    set(CMAKE_BUILD_TYPE "Shipping")
    gpApplyGraphicalPlaygroundDefaultPolicy()
    gpbt_assertEqual("${CMAKE_RUNTIME_OUTPUT_DIRECTORY}" "${CMAKE_SOURCE_DIR}/binaries/bin${expectedSuffix}" "${description} (runtime)")
    gpbt_assertEqual("${CMAKE_LIBRARY_OUTPUT_DIRECTORY}" "${CMAKE_SOURCE_DIR}/binaries/lib${expectedSuffix}" "${description} (library)")
    gpbt_assertEqual("${CMAKE_ARCHIVE_OUTPUT_DIRECTORY}" "${CMAKE_SOURCE_DIR}/binaries/lib${expectedSuffix}" "${description} (archive)")
  endfunction()
  gpbt_testOutputDirectories(OFF "" "The shared directory should stay the default")
  gpbt_testOutputDirectories(ON "/Shipping" "Each configuration should get its own directory")
gpbt_endTestSection()
