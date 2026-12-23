# Copyright (c) - Graphical Playground. All rights reserved.
# For more information, see https://graphical-playground.com/legal
# mailto:support AT graphical-playground DOT com

include_guard(GLOBAL)

include(gp-build-tool/benchmarking/frameworks/googlebenchmark)
include(gp-build-tool/benchmarking/generate)

# @brief Resolve the benchmark framework of a registered target.
# @param[in] cleanName The clean (snake_case) name of the target.
# @param[out] outFramework The per-target FRAMEWORK override, else GPBT_BENCHMARK_FRAMEWORK. "NONE" when disabled.
function(gpbt_getBenchmarkFramework cleanName outFramework)
  gpbt_pushScope("${cleanName}")
  gpbt_getScopedProperty(_targetEnableBenchmarks _enabled)
  gpbt_getScopedProperty(_targetBenchmarkFramework _framework)
  gpbt_popScope()

  if(NOT _framework)
    set(_framework "${GPBT_BENCHMARK_FRAMEWORK}")
  endif()
  if(NOT _enabled OR NOT _framework)
    set(_framework "NONE")
  endif()

  set(${outFramework} "${_framework}" PARENT_SCOPE)
endfunction()

# @brief Explain why the current build cannot produce meaningful timings.
# @param[out] outError Reason, or an empty string when the build is suitable.
# @remarks Multi-config generators choose the configuration at build time, so Debug cannot be detected here.
function(gpbt_getBenchmarkBuildError outError)
  set(_error "")
  get_property(_isMultiConfig GLOBAL PROPERTY GENERATOR_IS_MULTI_CONFIG)
  if(NOT _isMultiConfig AND CMAKE_BUILD_TYPE STREQUAL "Debug")
    set(_error "Debug builds are not optimized")
  elseif(GPBT_SANITIZER_ADDRESS OR GPBT_SANITIZER_THREAD OR GPBT_SANITIZER_MEMORY OR GPBT_SANITIZER_UNDEFINED_BEHAVIOR)
    set(_error "sanitizers distort timings")
  endif()
  set(${outError} "${_error}" PARENT_SCOPE)
endfunction()

# @brief Validate the build and register the benchmark frameworks required by the current build.
# @remarks Called by gpbt_endBuildTool() before thirdparty resolution. Does nothing unless a target called
#          gpEnableBenchmarks() and its effective framework is not NONE.
#          Declaring gpStartThirdparty("googlebenchmark") in the project replaces the built-in version.
function(gpbt_initBenchmarkSystem)
  gpbt_logSection("Initializing benchmark framework")

  gpbt_getProperty(GPBT_TARGETS _allTargets)
  set(_frameworksNeeded "")
  foreach(_target IN LISTS _allTargets)
    gpbt_getBenchmarkFramework("${_target}" _framework)
    if(NOT _framework STREQUAL "NONE")
      list(APPEND _frameworksNeeded "${_framework}")
    endif()
  endforeach()

  if(NOT _frameworksNeeded)
    gpbt_log(INFO "No benchmarks to generate (GPBT_BENCHMARK_FRAMEWORK is NONE or no target called gpEnableBenchmarks())")
    return()
  endif()
  list(REMOVE_DUPLICATES _frameworksNeeded)

  gpbt_getBenchmarkBuildError(_buildError)
  if(_buildError)
    gpbt_log(FATAL "Benchmarks are enabled but ${_buildError}. Use Development, Profile or Shipping without sanitizers, or set GPBT_BENCHMARK_FRAMEWORK=NONE.")
  endif()

  # Two build directories writing to one output directory overwrite each other's shared libraries, and the
  # build system then sees them as up to date: the benchmark would silently measure the wrong configuration.
  get_property(_isMultiConfig GLOBAL PROPERTY GENERATOR_IS_MULTI_CONFIG)
  if(CMAKE_RUNTIME_OUTPUT_DIRECTORY AND NOT _isMultiConfig AND NOT GPBT_PER_CONFIG_OUTPUT_DIRECTORIES)
    cmake_path(IS_PREFIX CMAKE_BINARY_DIR "${CMAKE_RUNTIME_OUTPUT_DIRECTORY}" NORMALIZE _isPrivateOutput)
    if(NOT _isPrivateOutput)
      gpbt_log(WARNING "Benchmarks share '${CMAKE_RUNTIME_OUTPUT_DIRECTORY}' with other configurations and may load their libraries. Set GPBT_PER_CONFIG_OUTPUT_DIRECTORIES=ON.")
    endif()
  endif()

  gpbt_getProperty(GPBT_THIRDPARTY_PACKAGES _existing)
  foreach(_framework IN LISTS _frameworksNeeded)
    if(_framework STREQUAL "GOOGLEBENCHMARK")
      if("googlebenchmark" IN_LIST _existing)
        gpbt_log(INFO "  Google Benchmark  →  user-declared package")
      else()
        gpbt_registerGoogleBenchmarkFramework()
      endif()
    elseif(_framework STREQUAL "CUSTOM")
      if(NOT GPBT_BENCHMARK_FRAMEWORK_CUSTOM_TARGET)
        gpbt_log(FATAL "The CUSTOM benchmark framework needs GPBT_BENCHMARK_FRAMEWORK_CUSTOM_TARGET. Set it to the CMake target name your framework provides.")
      endif()
      gpbt_log(INFO "  CUSTOM            →  '${GPBT_BENCHMARK_FRAMEWORK_CUSTOM_TARGET}'")
    else()
      gpbt_log(FATAL "Unknown benchmark framework '${_framework}'. Valid values: NONE | GOOGLEBENCHMARK | CUSTOM")
    endif()
  endforeach()
endfunction()
