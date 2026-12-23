# Copyright (c) - Graphical Playground. All rights reserved.
# For more information, see https://graphical-playground.com/legal
# mailto:support AT graphical-playground DOT com

include_guard(GLOBAL)

# Global configuration for the build tool and its tests.
set(GPBT_CURRENT_VERSION "0.4.0")

# General options
set(GPBT_ALLOWED_CONFIGS "Debug;Development;Profile;Shipping")

# Options of the unit tests for the build tool
option(GPBT_TESTS_ENABLED "Set to true to run build tool tests" FALSE)
option(GPBT_TESTS_FILTER_SECTION "If set, only run test sections that contain this string in their name" "")

# Specific options
option(GPBT_RUNNING_IN_CI "Set to true if the build tool is being run in a CI environment" FALSE)

# Logging
option(GPBT_LOG_PREFIX_ENABLED "Set to true to enable log prefix" FALSE)
option(GPBT_TREAT_WARNINGS_AS_FATAL "Set to true to treat warnings as fatal errors" FALSE)
option(GPBT_TREAT_ERRORS_AS_FATAL "Set to true to treat errors as fatal" FALSE)
option(GPBT_LOG_VERBOSE_ENABLED "Set to true to enable verbose logging" FALSE)
option(GPBT_LOG_BANNER_ENABLED "Set to true to enable log banner" TRUE)
option(GPBT_DUMP_TARGETS_PROPERTIES "Set to true to dump target properties after configuration" FALSE)

# Building options
option(GPBT_IS_MONOLITHIC "Set to true to link every module statically into each executable" FALSE)
option(GPBT_WINDOWS_EXPORT_ALL_SYMBOLS "Export every symbol of shared modules on Windows, not only the ones marked with an API macro" ON)
option(GPBT_ENABLE_AVX2 "Compile every target, thirdparty included, for x64 CPUs with AVX2 and FMA" FALSE)

# Source discovery: set to FALSE in CI environments where filesystem polling is expensive.
option(GPBT_CONFIGURE_DEPENDS "Rerun CMake configure when globbed source files change" TRUE)

# Output directories. Multi-config generators always use one directory per configuration.
option(GPBT_PER_CONFIG_OUTPUT_DIRECTORIES "Write binaries to binaries/bin/<config> with single-config generators too" FALSE)

# Install export set name. All targets are added to this CMake export set.
# Change this to match your project's find_package() name.
set(GPBT_INSTALL_EXPORT_NAME "GPTargets" CACHE STRING "Name of the CMake install export set")

# Dependency graph export (Graphviz DOT format).
# Render with: dot -Tsvg <file> -o <file>.svg
option(GPBT_EXPORT_DEPENDENCY_GRAPH "Write a Graphviz DOT file of the target dependency graph after configuration" FALSE)
set(GPBT_DEPENDENCY_GRAPH_FILE "${CMAKE_BINARY_DIR}/gpbt_dependency_graph.dot" CACHE FILEPATH "Output path for the dependency graph DOT file")

# Dependency graph export (Mermaid format).
# Render with: mermaid-cli or paste into any markdown viewer with mermaid support.
option(GPBT_EXPORT_MERMAID_GRAPH "Write a Mermaid file of the target dependency graph after configuration" FALSE)
set(GPBT_MERMAID_GRAPH_FILE "${CMAKE_BINARY_DIR}/gpbt_dependency_graph.mmd" CACHE FILEPATH "Output path for the dependency graph Mermaid file")

# Thirdparty package management
set(GPBT_THIRDPARTY_MODE "AUTO" CACHE STRING "Thirdparty resolution mode: AUTO (binary-first with source fallback), SOURCE (always build from source), BINARY (prebuilt only)")
set_property(CACHE GPBT_THIRDPARTY_MODE PROPERTY STRINGS AUTO SOURCE BINARY)
option(GPBT_THIRDPARTY_UPDATES_DISCONNECTED "Skip network checks for already-fetched thirdparty packages (faster reconfigure)" ON)

# Download cache shared by every build directory. Only archives declared with a HASH are cached.
if(DEFINED ENV{GPBT_THIRDPARTY_CACHE_DIR})
  set(_gpbt_cacheDir "$ENV{GPBT_THIRDPARTY_CACHE_DIR}")
elseif(CMAKE_HOST_WIN32 AND DEFINED ENV{LOCALAPPDATA})
  set(_gpbt_cacheDir "$ENV{LOCALAPPDATA}/gpbt/downloads")
elseif(DEFINED ENV{XDG_CACHE_HOME})
  set(_gpbt_cacheDir "$ENV{XDG_CACHE_HOME}/gpbt/downloads")
elseif(DEFINED ENV{HOME})
  set(_gpbt_cacheDir "$ENV{HOME}/.cache/gpbt/downloads")
else()
  set(_gpbt_cacheDir "")
endif()
file(TO_CMAKE_PATH "${_gpbt_cacheDir}" _gpbt_cacheDir)
set(GPBT_THIRDPARTY_CACHE_DIR "${_gpbt_cacheDir}" CACHE PATH "Directory where downloaded thirdparty archives are kept (empty disables the cache)")

# Determine the smart default for libc++
set(GPBT_DEFAULT_USE_LIBCXX OFF)

# Enable by default ONLY for Clang on Linux/Unix systems
if (CMAKE_CXX_COMPILER_ID MATCHES "Clang" AND UNIX AND NOT APPLE)
  set(GPBT_DEFAULT_USE_LIBCXX ON)
endif()
option(GPBT_USE_LIBCXX "Use LLVM's libc++ instead of system libstdc++ (Recommended for Clang on Linux)" ${GPBT_DEFAULT_USE_LIBCXX})

# Test framework integration
# NONE       - gpEnableTests() is a no-op; no framework is fetched.
# GOOGLETEST - GoogleTest 1.17.0 is fetched via the thirdparty system; test executables link GTest::gtest_main.
# CATCH2     - Catch2 3.15.0 is fetched via the thirdparty system; test executables link Catch2::Catch2WithMain.
# CUSTOM     - Use a CMake target you provide; set GPBT_TEST_FRAMEWORK_CUSTOM_TARGET to its name.
#
# User override: declaring gpStartThirdparty("googletest") or gpStartThirdparty("catch2") before
# gpEndBuildTool() makes GPBT skip the built-in version and use your declared package instead.
# GPBT_TEST_FRAMEWORK default is intentionally set to NONE here so that projects
# that do not call gpApplyGraphicalPlaygroundDefaultPolicy() stay opt-out.
# gpApplyGraphicalPlaygroundDefaultPolicy() promotes it to GOOGLETEST when the
# user has not provided an explicit -DGPBT_TEST_FRAMEWORK=<value> override.
if(NOT DEFINED CACHE{GPBT_TEST_FRAMEWORK})
  set(GPBT_TEST_FRAMEWORK "NONE" CACHE STRING "Test framework used by gpEnableTests(): NONE | GOOGLETEST | CATCH2 | CUSTOM")
endif()
set_property(CACHE GPBT_TEST_FRAMEWORK PROPERTY STRINGS NONE GOOGLETEST CATCH2 CUSTOM)
set(GPBT_TEST_FRAMEWORK_CUSTOM_TARGET "" CACHE STRING "CMake target to link test executables against when GPBT_TEST_FRAMEWORK=CUSTOM")

set(GPBT_TEST_TIMEOUT 600 CACHE STRING "Seconds before CTest stops a test and reports it as failed")
option(GPBT_TEST_DISCOVERY "Register each GoogleTest case as its own CTest test instead of one per target" FALSE)

# Benchmark framework integration
# NONE            - gpEnableBenchmarks() generates nothing; no framework is fetched.
# GOOGLEBENCHMARK - Google Benchmark 1.10.0 is fetched via the thirdparty system.
# CUSTOM          - Use a CMake target you provide; set GPBT_BENCHMARK_FRAMEWORK_CUSTOM_TARGET to its name.
set(GPBT_BENCHMARK_FRAMEWORK "NONE" CACHE STRING "Benchmark framework used by gpEnableBenchmarks(): NONE | GOOGLEBENCHMARK | CUSTOM")
set_property(CACHE GPBT_BENCHMARK_FRAMEWORK PROPERTY STRINGS NONE GOOGLEBENCHMARK CUSTOM)
set(GPBT_BENCHMARK_FRAMEWORK_CUSTOM_TARGET "" CACHE STRING "CMake target to link benchmark executables against when the framework is CUSTOM")

# Sanitizer options
option(GPBT_SANITIZER_ADDRESS "Enable AddressSanitizer (ASan) for all targets" FALSE)
option(GPBT_SANITIZER_THREAD "Enable ThreadSanitizer (TSan) for all targets" FALSE)
option(GPBT_SANITIZER_MEMORY "Enable MemorySanitizer (MSan) for all targets" FALSE)
option(GPBT_SANITIZER_UNDEFINED_BEHAVIOR "Enable UndefinedBehaviorSanitizer (UBSan) for all targets" FALSE)
