# Copyright (c) - Graphical Playground. All rights reserved.
# For more information, see https://graphical-playground.com/legal
# mailto:support AT graphical-playground DOT com

include_guard(GLOBAL)

include(gp-build-tool/utilities/properties)
include(gp-build-tool/utilities/strings)
include(gp-build-tool/utilities/logger)

# @brief Restrict this package to a set of platforms; it is silently skipped on all others.
# @param[in] ... GP platform tokens: Windows | macOS | iOS | Android | Linux | FreeBSD
# @remarks If called multiple times, the lists are merged (union). If never called, the package
#          is considered valid on all platforms.
function(gpbt_thirdpartyRequiresPlatforms)
  gpbt_checkInThirdpartyDefinition("gpbt_thirdpartyRequiresPlatforms")

  if(NOT ARGN)
    gpbt_log(FATAL "gpThirdpartyRequiresPlatforms: at least one platform token is required")
  endif()

  foreach(_platform IN LISTS ARGN)
    gpbt_appendScopedProperty(_packageRequiredPlatforms "${_platform}")
  endforeach()

  gpbt_log(VERBOSE "  Required platforms: ${ARGN}")
endfunction()

# @brief Restrict this package to a set of compilers; it is silently skipped on all others.
# @param[in] ... GP compiler tokens: MSVC | Clang | GCC
# @remarks If called multiple times, the lists are merged (union). If never called, the package
#          is considered valid for all compilers.
function(gpbt_thirdpartyRequiresCompilers)
  gpbt_checkInThirdpartyDefinition("gpbt_thirdpartyRequiresCompilers")

  if(NOT ARGN)
    gpbt_log(FATAL "gpThirdpartyRequiresCompilers: at least one compiler token is required")
  endif()

  foreach(_compiler IN LISTS ARGN)
    gpbt_appendScopedProperty(_packageRequiredCompilers "${_compiler}")
  endforeach()

  gpbt_log(VERBOSE "  Required compilers: ${ARGN}")
endfunction()

# @brief Declare thirdparty packages that must be resolved before this one.
# @param[in] ... Names of other thirdparty packages (as passed to gpStartThirdparty).
# @remarks Needed when an upstream subproject looks for a sibling's target at configure time
#          (e.g. fastgltf checks `if(TARGET simdjson::simdjson)`). Packages are otherwise
#          resolved in registration order, which follows the alphabetical directory scan.
#          If called multiple times, the lists are merged (union).
function(gpbt_thirdpartyDependsOn)
  gpbt_checkInThirdpartyDefinition("gpbt_thirdpartyDependsOn")

  if(NOT ARGN)
    gpbt_log(FATAL "gpThirdpartyDependsOn: at least one package name is required")
  endif()

  foreach(_dependency IN LISTS ARGN)
    gpbt_convertCase(snake_case "${_dependency}" _cleanDependency)
    gpbt_appendScopedProperty(_packageDependencies "${_cleanDependency}")
  endforeach()

  gpbt_log(VERBOSE "  Depends on: ${ARGN}")
endfunction()
