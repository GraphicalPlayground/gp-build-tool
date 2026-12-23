# Copyright (c) - Graphical Playground. All rights reserved.
# For more information, see https://graphical-playground.com/legal
# mailto:support AT graphical-playground DOT com

include_guard(GLOBAL)

include(gp-build-tool/compilers/default)

# @brief Clang specialization of gpbt_applyBuildTypeFlags.
#
# Covers both clang (Linux/macOS/Android) and clang-cl (MSVC driver on Windows).
# clang-cl differences are gated on GP_COMPILER_CLANG_CL defined by the GPBT
# toolchain detection layer.
#
# Minimum supported Clang: 17 (full C++23, <expected>, deducing-this)
#
# Flag contract
#   -Wall -Wextra -Werror + curated set  – diagnostics
#   -fvisibility=hidden                  – default hidden ELF/Mach-O visibility
#   -ffunction-sections -fdata-sections  – per-symbol sections
#   -flto=thin                           – Profile, Shipping: ThinLTO (parallel, ~same quality as full)
#   -fwhole-program-vtables              – Profile, Shipping: devirtualize across TU boundaries
#
# Linker pairing
#   All configs  : -fuse-ld=lld (required for ThinLTO and -fwhole-program-vtables)
#   Profile, Shipping : -Wl,--gc-sections -Wl,-O3 -Wl,--as-needed (ELF)
#                  -Wl,-dead_strip (Mach-O / Apple)
function(gpbt_applyCompileFlags)
  gpbt_checkInTargetDefinition("gpbt_applyBuildTypeFlags")
  gpbt_runOnlyDuringPhase("CONFIGURATION")

  # Enforce minimum Clang version: 17 is required for full C++23 support.
  if(CMAKE_CXX_COMPILER_VERSION VERSION_LESS "17.0")
    gpbt_log(FATAL "Clang ${CMAKE_CXX_COMPILER_VERSION} is not supported. Minimum required version is Clang 17.")
  endif()

  gpbt_getScopedProperty(_targetEnableStrictWarnings enableStrictWarnings)
  gpbt_getScopedProperty(_targetEnableFastMath enableFastMath)
  gpbt_getLTOConfigs(ltoConfigs)

  gpbt_appendScopedProperty(_targetPrivateCompileOptions
    # Standard triad
    "$<$<BOOL:${enableStrictWarnings}>:-Wall>"
    "$<$<BOOL:${enableStrictWarnings}>:-Wextra>"
    "$<$<BOOL:${enableStrictWarnings}>:-Werror>"
    "$<$<BOOL:${enableStrictWarnings}>:-Wpedantic>"

    # OOP / virtual-dispatch correctness
    "$<$<BOOL:${enableStrictWarnings}>:-Wnon-virtual-dtor>"
    "$<$<BOOL:${enableStrictWarnings}>:-Woverloaded-virtual>"
    "$<$<BOOL:${enableStrictWarnings}>:-Wold-style-cast>"
    "$<$<BOOL:${enableStrictWarnings}>:-Wabstract-vbase-init>"    # Clang: warn on virtual base init in abstract class

    # Type-safety & implicit conversions
    "$<$<BOOL:${enableStrictWarnings}>:-Wconversion>"
    "$<$<BOOL:${enableStrictWarnings}>:-Wsign-conversion>"
    "$<$<BOOL:${enableStrictWarnings}>:-Wdouble-promotion>"
    "$<$<BOOL:${enableStrictWarnings}>:-Wcast-align>"
    "$<$<BOOL:${enableStrictWarnings}>:-Wshorten-64-to-32>"       # Clang: explicit 64->32 truncation

    # UB / correctness
    "$<$<BOOL:${enableStrictWarnings}>:-Wnull-dereference>"
    "$<$<BOOL:${enableStrictWarnings}>:-Wshadow>"
    "$<$<BOOL:${enableStrictWarnings}>:-Wunused>"
    "$<$<BOOL:${enableStrictWarnings}>:-Wimplicit-fallthrough>"
    "$<$<BOOL:${enableStrictWarnings}>:-Wformat=2>"
    "$<$<BOOL:${enableStrictWarnings}>:-Wunreachable-code>"
    "$<$<BOOL:${enableStrictWarnings}>:-Wunreachable-code-loop-increment>"
    "$<$<BOOL:${enableStrictWarnings}>:-Wloop-analysis>"
    "$<$<BOOL:${enableStrictWarnings}>:-Wmove>"
    "$<$<BOOL:${enableStrictWarnings}>:-Wrange-loop-analysis>"
    "$<$<BOOL:${enableStrictWarnings}>:-Wreturn-std-move>"

    # C++23 best-practice
    "$<$<BOOL:${enableStrictWarnings}>:-Wno-c++98-compat>"        # Suppress compat noise; we target C++23
    "$<$<BOOL:${enableStrictWarnings}>:-Wno-c++98-compat-pedantic>"

    # Readability / tooling
    "-fcolor-diagnostics"     # Force ANSI color even when stdout is piped to Ninja/cmake

    # Code Generation
    "-fstrict-aliasing"
    "-fvisibility=hidden"
    "-fvisibility-inlines-hidden"
    "-ffunction-sections"
    "-fdata-sections"
    "-fno-common"
    "-pipe"

    # Debug
    "$<$<CONFIG:Debug>:-O0>"
    "$<$<CONFIG:Debug>:-g3>"
    "$<$<CONFIG:Debug>:-fno-omit-frame-pointer>"
    "$<$<CONFIG:Debug>:-fno-inline>"
    "$<$<CONFIG:Debug>:-fno-optimize-sibling-calls>"
    "$<$<CONFIG:Debug>:-fstack-protector-strong>"

    # Development
    "$<$<CONFIG:Development>:-O2>"
    "$<$<CONFIG:Development>:-g>"
    "$<$<CONFIG:Development>:-fno-omit-frame-pointer>"
    "$<$<CONFIG:Development>:-fstack-protector>"

    # Profile: the code generation of Shipping, plus what a profiler needs
    "$<$<CONFIG:Profile>:-g>"
    "$<$<CONFIG:Profile>:-fno-omit-frame-pointer>"
    # PGO instrumentation, wire via gpbt_getScopedProperty when a .profdata file is present:
    # "$<$<AND:$<CONFIG:Profile>,$<BOOL:${enablePGOInstrument}>>:-fprofile-instr-generate>"

    # Profile and Shipping
    "$<$<CONFIG:Profile,Shipping>:-O3>"
    "$<$<CONFIG:${ltoConfigs}>:-flto=thin>"
    "$<$<CONFIG:${ltoConfigs}>:-fwhole-program-vtables>"
    "$<$<CONFIG:Profile,Shipping>:-fno-semantic-interposition>"
    "$<$<CONFIG:Profile,Shipping>:-fmerge-all-constants>"
    "$<$<CONFIG:Profile,Shipping>:-fno-stack-protector>"

    # Shipping
    "$<$<CONFIG:Shipping>:-fomit-frame-pointer>"
    "$<$<CONFIG:Shipping>:-fno-unwind-tables>"
    "$<$<CONFIG:Shipping>:-fno-asynchronous-unwind-tables>"
    # PGO use, wire via gpbt_getScopedProperty if a .profdata file is present:
    # "$<$<AND:$<CONFIG:Shipping>,$<BOOL:${enablePGOUse}>>:-fprofile-instr-use=${GP_PGO_PROFILE_PATH}>"

    # Opt-in per module with gpEnableFastMath(), in every configuration so that results do not depend on it
    "$<$<BOOL:${enableFastMath}>:-ffast-math>"
  )

  # Preprocessor definitions are routed through compile_definitions (not compile_options) so
  # they are visible to CMake's definition management and IDE generators.
  gpbt_appendScopedProperty(_targetPrivateCompileDefinitions
    # Debug, libc++ bounds checking (Clang's stdlib)
    "$<$<CONFIG:Debug>:DEBUG>"
    "$<$<CONFIG:Debug>:_DEBUG>"
    "$<$<CONFIG:Debug>:_LIBCPP_DEBUG=1>"

    # Development / Profile / Shipping, disable assert guards
    "$<$<CONFIG:Development>:NDEBUG>"
    "$<$<CONFIG:Profile>:NDEBUG>"
    "$<$<CONFIG:Profile>:GPBT_PROFILE=1>"
    "$<$<CONFIG:Shipping>:NDEBUG>"
    "$<$<CONFIG:Shipping>:GPBT_SHIPPING=1>"
  )

  # Store the ThinLTO flag so the active linker file can append it to link options.
  # lld.cmake and ld64.cmake read _targetLTOFlag to complete the LTO setup.
  gpbt_setScopedProperty(_targetLTOFlag "$<$<CONFIG:${ltoConfigs}>:-flto=thin>")
endfunction()
