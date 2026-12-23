# Copyright (c) - Graphical Playground. All rights reserved.
# For more information, see https://graphical-playground.com/legal
# mailto:support AT graphical-playground DOT com

include_guard(GLOBAL)

include(gp-build-tool/targets/default)
include(gp-build-tool/targets/api/autoscan)
include(gp-build-tool/targets/api/build-tool)
include(gp-build-tool/targets/api/compile-definitions)
include(gp-build-tool/targets/api/compile-options)
include(gp-build-tool/targets/api/dependencies)
include(gp-build-tool/targets/api/link-options)
include(gp-build-tool/targets/api/metadata)
include(gp-build-tool/targets/api/options)
include(gp-build-tool/targets/api/sources)
include(gp-build-tool/utilities/logger)
include(gp-build-tool/utilities/git)
include(gp-build-tool/thirdparty/core)
include(gp-build-tool/testing/core)
include(gp-build-tool/benchmarking/core)

# @brief Apply the default policies and configurations for Graphical Playground targets.
macro(gpApplyGraphicalPlaygroundDefaultPolicy)
  # Enforce C++23 globally
  set(CMAKE_CXX_STANDARD 23)
  set(CMAKE_CXX_STANDARD_REQUIRED ON)
  set(CMAKE_CXX_EXTENSIONS OFF) # Forces standard C++ (no GCC extensions)
  set(CMAKE_CXX_SCAN_FOR_MODULES OFF)

  # Change the default output directories for all targets to be under the "binaries" folder in the source directory.
  # Single-config generators share it between configurations unless GPBT_PER_CONFIG_OUTPUT_DIRECTORIES is ON.
  set(_gpbt_outputSuffix "")
  if(GPBT_PER_CONFIG_OUTPUT_DIRECTORIES AND NOT CMAKE_CONFIGURATION_TYPES)
    set(_gpbt_outputSuffix "/${CMAKE_BUILD_TYPE}")
  endif()
  set(CMAKE_ARCHIVE_OUTPUT_DIRECTORY ${CMAKE_SOURCE_DIR}/binaries/lib${_gpbt_outputSuffix})
  set(CMAKE_LIBRARY_OUTPUT_DIRECTORY ${CMAKE_SOURCE_DIR}/binaries/lib${_gpbt_outputSuffix})
  set(CMAKE_RUNTIME_OUTPUT_DIRECTORY ${CMAKE_SOURCE_DIR}/binaries/bin${_gpbt_outputSuffix})

  # Put Debug/Release in subfolders (Bin/Debug, Bin/Release)
  foreach(OUTPUTCONFIG ${CMAKE_CONFIGURATION_TYPES})
    string(TOUPPER ${OUTPUTCONFIG} OUTPUTCONFIG)
    set(CMAKE_RUNTIME_OUTPUT_DIRECTORY_${OUTPUTCONFIG} ${CMAKE_SOURCE_DIR}/binaries/bin/${OUTPUTCONFIG})
    set(CMAKE_LIBRARY_OUTPUT_DIRECTORY_${OUTPUTCONFIG} ${CMAKE_SOURCE_DIR}/binaries/lib/${OUTPUTCONFIG})
    set(CMAKE_ARCHIVE_OUTPUT_DIRECTORY_${OUTPUTCONFIG} ${CMAKE_SOURCE_DIR}/binaries/lib/${OUTPUTCONFIG})
  endforeach()

  # Enable Position Independent Code (PIC) for static libraries to allow linking into shared libraries on all platforms
  set(CMAKE_POSITION_INDEPENDENT_CODE ON)

  # Promote GPBT_TEST_FRAMEWORK from NONE (the config.cmake sentinel) to GOOGLETEST
  # as the recommended GP default.  Only changes the value when it is still NONE,
  # which means: not overridden by -DGPBT_TEST_FRAMEWORK=<x> on the CLI and not
  # already set to something else by project code that runs before this macro.
  if(GPBT_TEST_FRAMEWORK STREQUAL "NONE")
    set(GPBT_TEST_FRAMEWORK "GOOGLETEST" CACHE STRING "Test framework used by gpEnableTests(): NONE | GOOGLETEST | CATCH2 | CUSTOM" FORCE)
  endif()

  if (CMAKE_CXX_COMPILER_ID MATCHES "Clang" AND UNIX AND NOT APPLE)
    set(GPBT_USE_LIBCXX ON)
  endif()

  set(GPBT_EXPORT_MERMAID_GRAPH ON CACHE BOOL "Write a Mermaid file of the target dependency graph after configuration" FORCE)
endmacro()

# @brief Start the build tool definition. This function should be called at the beginning of the CMakeLists.txt file to
# initialize the build tool and set up any necessary properties or configurations.
# @remarks This function must be paired with a corresponding gpEndBuildTool() call to properly close the build tool definition.
macro(gpStartBuildTool)
  gpbt_startBuildTool()
endmacro()

# @brief Finalize the build tool: sort targets, configure them, and write the install export.
# @remarks Must be called after gpStartBuildTool().
macro(gpEndBuildTool)
  gpbt_endBuildTool()
endmacro()

# @brief Recursively scan directories for CMakeLists.txt files and register their targets.
# @param[in] ... Directories to scan (relative to caller or absolute).
# @remarks Must be called inside gpStartBuildTool/gpEndBuildTool.
macro(gpBuildToolAutoScan)
  gpbt_autoScanTargets(${ARGN})
endmacro()

# Target Definition

# @brief Start a target definition.
# @param[in] targetType "executable" | "module" | "plugin"
# @param[in] targetName Name of the target. Supports "/" for hierarchies (e.g. "rhi/d3d12").
# @remarks Must be paired with gpEndTarget().
macro(gpStartTarget targetType targetName)
  gpbt_startTarget("${targetType}" "${targetName}" "${CMAKE_CURRENT_LIST_DIR}")
endmacro()

# @brief Close the current target definition.
macro(gpEndTarget)
  gpbt_endTarget()
endmacro()

# @brief Start a module (library) target definition.
macro(gpStartModule moduleName)
  gpStartTarget("module" "${moduleName}")
endmacro()

# @brief Close the current module target definition.
macro(gpEndModule)
  gpEndTarget()
endmacro()

# @brief Start a plugin target definition.
macro(gpStartPlugin pluginName)
  gpStartTarget("plugin" "${pluginName}")
endmacro()

# @brief Close the current plugin target definition.
macro(gpEndPlugin)
  gpEndTarget()
endmacro()

# @brief Start an executable target definition.
macro(gpStartExecutable executableName)
  gpStartTarget("executable" "${executableName}")
endmacro()

# @brief Close the current executable target definition.
macro(gpEndExecutable)
  gpEndTarget()
endmacro()

# Sources

# @brief Add source file(s) to the current target (absolute or relative to target directory).
macro(gpAddSourceFile)
  gpbt_addSourceFile(${ARGN})
endmacro()

# @brief Add all C/C++ sources found recursively under a directory.
macro(gpAddSourceDirectory)
  gpbt_addSourceDirectory(${ARGN})
endmacro()

# @brief Add sources matching a glob pattern.
macro(gpAddSourcePattern)
  gpbt_addSourcePattern(${ARGN})
endmacro()

# @brief Exclude source file(s) from the current target.
macro(gpExcludeSourceFile)
  gpbt_excludeSourceFile(${ARGN})
endmacro()

# @brief Exclude all sources under a directory from the current target.
macro(gpExcludeSourceDirectory)
  gpbt_excludeSourceDirectory(${ARGN})
endmacro()

# @brief Exclude sources matching a glob pattern from the current target.
macro(gpExcludeSourcePattern)
  gpbt_excludeSourcePattern(${ARGN})
endmacro()

# Dependencies

# @brief Add a dependency to the current target.
# @param[in] visibility PUBLIC | PRIVATE | INTERNAL | DYNAMIC
#   INTERNAL  - like PRIVATE but headers are also accessible to other modules in the graph.
#   DYNAMIC   - affects build order only; the dependency is loaded at runtime via dlopen/LoadLibrary.
# @param[in] ... Target name(s). Internal GP targets are resolved by name; others pass through.
macro(gpAddDependency visibility)
  gpbt_addDependency("${visibility}" ${ARGN})
endmacro()

# Compile Definitions

# @brief Add preprocessor definition(s) to the current target.
# @param[in] visibility PUBLIC | PRIVATE | INTERNAL
# @param[in] ... Definition(s): "FOO", "FOO=1", "$<$<CONFIG:Debug>:FLAG=1>".
macro(gpAddCompileDefinition visibility)
  gpbt_addCompileDefinition("${visibility}" ${ARGN})
endmacro()

# Compile Options

# @brief Add compiler flag(s) to the current target.
# @param[in] visibility PUBLIC | PRIVATE | INTERNAL
# @param[in] ... Flag(s): "-march=native", "/favor:INTEL64".
macro(gpAddCompileOption visibility)
  gpbt_addCompileOption("${visibility}" ${ARGN})
endmacro()

# Link Options

# @brief Add linker flag(s) to the current target.
# @param[in] visibility PUBLIC | PRIVATE | INTERNAL
# @param[in] ... Flag(s): "-Wl,--version-script=foo.map", "/SUBSYSTEM:CONSOLE".
macro(gpAddLinkOption visibility)
  gpbt_addLinkOption("${visibility}" ${ARGN})
endmacro()

# Target Options

# @brief Mark the current module as header-only (creates an INTERFACE library).
macro(gpSetHeaderOnly)
  gpbt_setHeaderOnly()
endmacro()

# @brief Enable Unity Build (batch-compile TUs for faster builds).
macro(gpEnableUnityBuild)
  gpbt_enableUnityBuild()
endmacro()

# @brief Disable strict warnings (-Wall/-Werror / /W4/WX) for the current target.
macro(gpDisableStrictWarnings)
  gpbt_disableStrictWarnings()
endmacro()

# @brief Relax IEEE-754 rules for the current target (-ffast-math, or /fp:fast on Windows). Off by default.
macro(gpEnableFastMath)
  gpbt_enableFastMath()
endmacro()

# @brief Force the current module to link as a static library.
macro(gpSetStatic)
  gpbt_setStatic()
endmacro()

# @brief Force the current module to link as a shared library.
macro(gpSetShared)
  gpbt_setShared()
endmacro()

# @brief Enable tests for the current target.
# @param[in] FRAMEWORK (optional) Per-target override: GOOGLETEST | CATCH2 | CUSTOM.
#   If omitted the global GPBT_TEST_FRAMEWORK setting is used.
# @param[in] WHITEBOX (optional) Tests also get the module's INTERNAL/PRIVATE include dirs,
#   dependencies and compile definitions.
macro(gpEnableTests)
  gpbt_enableTests(${ARGN})
endmacro()

# @brief Enable benchmarks for the current target.
# @param[in] FRAMEWORK (optional) Per-target override: GOOGLEBENCHMARK | CUSTOM.
#   If omitted the global GPBT_BENCHMARK_FRAMEWORK setting is used.
# @param[in] WHITEBOX (optional) Benchmarks also get the module's INTERNAL/PRIVATE include dirs and dependencies.
# @param[in] DEPENDENCIES (optional) Modules or targets linked into the benchmark executable only.
macro(gpEnableBenchmarks)
  gpbt_enableBenchmarks(${ARGN})
endmacro()

# @brief Enable per-target example infrastructure (reserved).
macro(gpEnableExamples)
  gpbt_enableExamples()
endmacro()

# @brief Add a precompiled header to the current target.
# @param[in] headerFile Path to the header (absolute or relative to target directory).
macro(gpAddPrecompiledHeader headerFile)
  gpbt_addPrecompiledHeader("${headerFile}")
endmacro()

# Target Metadata

# @brief Override the IDE folder for the current target.
# @param[in] folderName Folder path in the IDE (e.g., "engine/runtime").
macro(gpSetFolder folderName)
  gpbt_setFolder("${folderName}")
endmacro()

# @brief Add an additional CMake alias to the current target.
# @param[in] aliasName Alias name (e.g., "mylib::v2").
macro(gpAddAlias aliasName)
  gpbt_addAlias("${aliasName}")
endmacro()

# @brief Mark the current executable as a GUI application on Windows (WinMain, no console window).
macro(gpSetGuiExecutable)
  gpbt_setGuiExecutable()
endmacro()

# @brief Set a custom entry point source file for the current executable.
# @param[in] entryPointFile Path to the entry point source (absolute or relative).
macro(gpSetEntryPoint entryPointFile)
  gpbt_setEntryPoint("${entryPointFile}")
endmacro()

# @brief Add a platform resource file to the current executable (e.g., a .rc file on Windows).
# @param[in] resourceFile Path to the resource file (absolute or relative).
macro(gpAddResourceFile resourceFile)
  gpbt_addResourceFile("${resourceFile}")
endmacro()

# Thirdparty Package Management

# @brief Open a thirdparty package definition.
# @param[in] packageName  Name of the package (e.g. "sdl2", "physx", "nlohmann-json").
# @param[in] VERSION      Version string (e.g. "2.30.3"). Used for logging and cache keys.
# @remarks Must be paired with gpEndThirdparty(). Call from thirdparty/<name>/CMakeLists.txt.
macro(gpStartThirdparty packageName)
  gpbt_startThirdparty("${packageName}" ${ARGN})
endmacro()

# @brief Close the current thirdparty package definition.
macro(gpEndThirdparty)
  gpbt_endThirdparty()
endmacro()

# @brief Declare the source archive for this package (tar.gz or zip, no git).
# @param[in] URL          Archive URL (tar.gz or zip).
# @param[in] HASH         CMake hash string (e.g. "SHA256=abc123...").
# @param[in] TARGET       (Optional) CMake target name the subproject exports. Defaults to "<name>::<name>".
# @param[in] PATCH_COMMAND (Optional, multi-value) Command tokens run once after extraction.
#                         Example: git apply ${CMAKE_CURRENT_LIST_DIR}/my.patch
macro(gpThirdpartySource)
  gpbt_thirdpartySource(${ARGN})
endmacro()

# @brief Declare a Git repository as the source for this package.
# @param[in] REPOSITORY    Git clone URL (HTTPS or SSH).
# @param[in] TAG           Commit hash, branch name, or tag name.
# @param[in] SHALLOW       (Flag) Shallow clone (--depth 1). Valid for branches and tags only.
# @param[in] TARGET        (Optional) CMake target name the subproject exports. Defaults to "<name>::<name>".
# @param[in] PATCH_COMMAND (Optional, multi-value) Command tokens run once after checkout.
#                         Example: git apply ${CMAKE_CURRENT_LIST_DIR}/my.patch
macro(gpThirdpartyGit)
  gpbt_thirdpartyGit(${ARGN})
endmacro()

# @brief Declare a prebuilt binary archive for a specific platform / compiler combination.
# @param[in] PLATFORMS  GP platform tokens to match: Windows | macOS | iOS | Android | Linux | FreeBSD
# @param[in] COMPILERS  GP compiler tokens to match: MSVC | Clang | GCC  (empty = any)
# @param[in] URL        Download URL of the prebuilt archive.
# @param[in] HASH       CMake hash string (e.g. "SHA256=abc123...").
macro(gpThirdpartyBinary)
  gpbt_thirdpartyBinary(${ARGN})
endmacro()

# @brief Declare that this package should be resolved from the host system.
# @param[in] FIND_PACKAGE <name>   Use CMake find_package(). Combine with TARGET and COMPONENTS.
# @param[in] TARGET <target>       Imported target name produced by find_package() (optional).
# @param[in] COMPONENTS <comp...>  Components passed to find_package() (optional).
# @param[in] FRAMEWORK <name...>   Apple system frameworks: creates -framework <name> link flags.
# @param[in] WINDOWS_SDK LIBS <lib...>  Windows SDK libraries (d3d12, dxgi, d3dcompiler, ...).
macro(gpThirdpartySystem)
  gpbt_thirdpartySystem(${ARGN})
endmacro()

# @brief Restrict this package to specific platforms; silently skipped on all others.
# @param[in] ... GP platform tokens: Windows | macOS | iOS | Android | Linux | FreeBSD
macro(gpThirdpartyRequiresPlatforms)
  gpbt_thirdpartyRequiresPlatforms(${ARGN})
endmacro()

# @brief Restrict this package to specific compilers; silently skipped on all others.
# @param[in] ... GP compiler tokens: MSVC | Clang | GCC
macro(gpThirdpartyRequiresCompilers)
  gpbt_thirdpartyRequiresCompilers(${ARGN})
endmacro()

# @brief Declare thirdparty packages that must be resolved before this one.
# @param[in] ... Names of other thirdparty packages (as passed to gpStartThirdparty).
macro(gpThirdpartyDependsOn)
  gpbt_thirdpartyDependsOn(${ARGN})
endmacro()

# @brief Pass extra CMake cache variables when building this package from source.
# @param[in] ... KEY=VALUE pairs forwarded to the subproject's CMake configuration.
macro(gpThirdpartySetCMakeArgs)
  gpbt_thirdpartySetCMakeArgs(${ARGN})
endmacro()

# @brief Override the thirdparty resolution mode.
# @param[in] mode  AUTO (binary-first) | SOURCE (always build from source) | BINARY (prebuilt only)
# @remarks Inside a gpStartThirdparty block: applies only to that package.
#          Outside any block: sets the project-wide default (all packages).
macro(gpSetThirdpartyMode mode)
  gpbt_setThirdpartyMode("${mode}")
endmacro()

# @brief Strip error-promotion compiler flags from CMAKE_CXX_FLAGS / CMAKE_C_FLAGS
#        before this package's source build runs.
# @remarks Use for any upstream package whose sources trigger warnings under -Werror / /WX.
#          Only affects packages resolved via gpThirdpartySource(); binary and system
#          packages are unaffected.
macro(gpThirdpartyDisableStrictWarnings)
  gpbt_thirdpartyDisableStrictWarnings()
endmacro()

# @brief Declare source files that GPBT should compile for this thirdparty dependency.
# @param[in] ... Source file paths (relative to the thirdparty source dir, absolute, or generator expressions).
macro(gpThirdpartySetSources)
  gpbt_thirdpartySetSources(${ARGN})
endmacro()

# @brief Declare platform-specific source files for this thirdparty dependency.
# @param[in] ... Platform sections keyed by GP platform tokens (Windows, macOS, iOS, Android, Linux, FreeBSD).
macro(gpThirdpartySetSourcesByPlatform)
  gpbt_thirdpartySetSourcesByPlatform(${ARGN})
endmacro()

# @brief Declare include directories exposed through the GPBT-managed thirdparty target.
# @param[in] ... Directory paths (relative to the thirdparty source dir, absolute, or generator expressions).
#                Optional PUBLIC | PRIVATE | INTERFACE keywords (default: PUBLIC).
macro(gpThirdpartySetIncludeDirectories)
  gpbt_thirdpartySetIncludeDirectories(${ARGN})
endmacro()

# @brief Control the CMake library type for GPBT-managed thirdparty target generation.
# @param[in] libraryType STATIC | SHARED | MODULE | OBJECT | INTERFACE
macro(gpThirdpartySetLibraryType libraryType)
  gpbt_thirdpartySetLibraryType("${libraryType}")
endmacro()

# @brief Declare compile definitions for the thirdparty target.
# @param[in] ... Preprocessor definitions. Optional PUBLIC | PRIVATE | INTERFACE keywords (default: PUBLIC).
macro(gpThirdpartySetCompileDefinitions)
  gpbt_thirdpartySetCompileDefinitions(${ARGN})
endmacro()

# @brief Declare compiler options for the thirdparty target.
# @param[in] ... Compiler flags. Optional PUBLIC | PRIVATE | INTERFACE keywords (default: PRIVATE).
macro(gpThirdpartySetCompileOptions)
  gpbt_thirdpartySetCompileOptions(${ARGN})
endmacro()

# @brief Declare additional libraries required by the thirdparty target.
# @param[in] ... Library targets or link flags. Optional PUBLIC | PRIVATE | INTERFACE keywords (default: PUBLIC).
macro(gpThirdpartySetLinkLibraries)
  gpbt_thirdpartySetLinkLibraries(${ARGN})
endmacro()

# @brief Declare required CMake compile features for the thirdparty target.
# @param[in] ... Compile features (e.g. cxx_std_17). Optional PUBLIC | PRIVATE | INTERFACE keywords (default: PUBLIC).
macro(gpThirdpartySetCompileFeatures)
  gpbt_thirdpartySetCompileFeatures(${ARGN})
endmacro()

# @brief Control POSITION_INDEPENDENT_CODE on a GPBT-managed thirdparty target.
# @param[in] enabled ON | OFF
macro(gpThirdpartySetPositionIndependentCode enabled)
  gpbt_thirdpartySetPositionIndependentCode("${enabled}")
endmacro()

# @brief Log a message at the given severity level.
# @param[in] severity ERROR | FATAL | WARNING | INFO | SUCCESS | DEBUG | VERBOSE | BULLET
# @param[in] ... Message tokens, joined with spaces.
macro(gpLog)
  gpbt_log(${ARGN})
endmacro()

# @brief Checks if Git is available on the system.
# @param[out] outputVariable The variable to store the result (TRUE if Git is available, FALSE otherwise).
macro(gpIsGitAvailable outputVariable)
  gpbt_isGitAvailable(${outputVariable})
endmacro()

# @brief Retrieves the current Git branch name.
# @param[out] outputBranch The variable to store the current Git branch name.
macro(gpGetGitBranch outputBranch)
  gpbt_getGitBranch(${outputBranch})
endmacro()

# @brief Retrieves the current Git commit hash.
# @param[out] outputHash The variable to store the current Git commit hash.
macro(gpGetGitCommitHash outputHash)
  gpbt_getGitCommitHash(${outputHash})
endmacro()

# @brief Retrieves the short version of the current Git commit hash.
# @param[out] outputHash The variable to store the short Git commit hash.
macro(gpGetShortGitCommitHash outputHash)
  gpbt_getShortGitCommitHash(${outputHash})
endmacro()

# @brief Retrieves the date of the current Git commit.
# @param[out] outputDate The variable to store the date of the current Git commit.
macro(gpGetGitCommitDate outputDate)
  gpbt_getGitCommitDate(${outputDate})
endmacro()

# @brief Retrieves the message of the current Git commit.
# @param[out] outputMessage The variable to store the message of the current Git commit.
macro(gpGetGitCommitMessage outputMessage)
  gpbt_getGitCommitMessage(${outputMessage})
endmacro()

# @brief Retrieves the author of the current Git commit.
# @param[out] outputAuthor The variable to store the author of the current Git commit.
macro(gpGetGitCommitAuthor outputAuthor)
  gpbt_getGitCommitAuthor(${outputAuthor})
endmacro()

# @brief Retrieves the committer of the current Git commit.
# @param[out] outputCommitter The variable to store the committer of the current Git
macro(gpGetGitCommitCommitter outputCommitter)
  gpbt_getGitCommitter(${outputCommitter})
endmacro()

# @brief Retrieves the email of the author of the current Git commit.
# @param[out] outputEmail The variable to store the email of the author of the current Git commit.
macro(gpGetGitCommitAuthorEmail outputEmail)
  gpbt_getGitCommitAuthorEmail(${outputEmail})
endmacro()

# @brief Retrieves the email of the committer of the current Git commit.
# @param[out] outputEmail The variable to store the email of the committer of the current Git commit.
macro(gpGetGitCommitCommitterEmail outputEmail)
  gpbt_getGitCommitterEmail(${outputEmail})
endmacro()

# @brief Retrieves the remote URL of the Git repository.
# @param[out] outputUrl The variable to store the remote URL of the Git repository.
macro(gpGetGitRemoteUrl outputUrl)
  gpbt_getGitRemoteUrl(${outputUrl})
endmacro()

# @brief Retrieves the name of the remote of the Git repository.
# @param[out] outputName The variable to store the name of the remote of the Git repository.
macro(gpGetGitRemoteName outputName)
  gpbt_getGitRemoteName(${outputName})
endmacro()

# @brief Retrieves the name of the remote branch of the Git repository.
# @param[out] outputBranch The variable to store the name of the remote branch of the Git repository.
macro(gpGetGitRemoteBranch outputBranch)
  gpbt_getGitRemoteBranch(${outputBranch})
endmacro()

# @brief Checks if the Git working tree is dirty (has uncommitted changes).
# @param[out] outputDirty The variable to store the result (TRUE if dirty, FALSE otherwise).
macro(gpIsGitWorkingTreeDirty outputDirty)
  gpbt_isGitWorkingTreeDirty(${outputDirty})
endmacro()

# @brief Checks if the current directory is inside a Git repository.
# @param[out] outputIsRepo The variable to store the result (TRUE if inside a Git repository, FALSE otherwise).
macro(gpIsGitRepository outputIsRepo)
  gpbt_isGitRepository(${outputIsRepo})
endmacro()

# @brief Retrieves the Git describe string for the current commit.
# @param[out] outputDescribe The variable to store the Git describe string.
macro(gpGetGitDescribe outputDescribe)
  gpbt_getGitDescribe(${outputDescribe})
endmacro()

# @brief Retrieves the latest Git tag in the repository.
# @param[out] outputTag The variable to store the latest Git tag.
macro(gpGetGitLatestTag outputTag)
  gpbt_getGitLatestTag(${outputTag})
endmacro()

# @brief Retrieves the root directory of the Git repository.
# @param[out] outputRoot The variable to store the root directory of the Git repository.
macro(gpGetGitRepoRoot outputRoot)
  gpbt_getGitRepoRoot(${outputRoot})
endmacro()

# @brief Updates Git submodules in the repository.
# @param[in] forceUpdate If TRUE, forces the update of submodules even if they are already initialized.
macro(gpUpdateGitSubmodules forceUpdate)
  gpbt_updateGitSubmodules(${forceUpdate})
endmacro()
