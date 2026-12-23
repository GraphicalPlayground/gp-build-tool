# Copyright (c) - Graphical Playground. All rights reserved.
# For more information, see https://graphical-playground.com/legal
# mailto:support AT graphical-playground DOT com

include_guard(GLOBAL)

include(gp-build-tool/utilities/properties)
include(gp-build-tool/utilities/strings)
include(gp-build-tool/utilities/logger)
include(gp-build-tool/targets/utilities/target-props)

# @brief Stub compile-flag function overridden by each compiler specialization.
#        Compiler files (gcc.cmake, clang.cmake, msvc.cmake) override this function
#        with compiler-specific compile flags. They also set _targetLTOFlag if LTO
#        is enabled so the linker file can add the matching link-time flag.
function(gpbt_applyCompileFlags)
  gpbt_checkInTargetDefinition("gpbt_applyCompileFlags")
  gpbt_runOnlyDuringPhase("CONFIGURATION")
  # Default: no-op. Overridden by compiler-specific files.
endfunction()

# @brief Stub linker-flag function overridden by each linker specialization.
#        Linker files (ld.cmake, lld.cmake, ld64.cmake, msvc-link.cmake) override
#        this function with linker-specific flags. They read _targetLTOFlag to
#        append the matching LTO pass-through flag at link time.
function(gpbt_applyLinkerFlags)
  gpbt_checkInTargetDefinition("gpbt_applyLinkerFlags")
  gpbt_runOnlyDuringPhase("CONFIGURATION")
  # Default: no-op. Overridden by linker-specific files.
endfunction()

# @brief Validate that no incompatible sanitizer combination is enabled.
#        ASan/TSan/MSan are mutually exclusive at runtime; mixing them produces
#        undefined behavior or build failures.
function(gpbt_validateSanitizerOptions)
  if(GPBT_SANITIZER_ADDRESS AND GPBT_SANITIZER_THREAD)
    gpbt_log(FATAL "GPBT_SANITIZER_ADDRESS and GPBT_SANITIZER_THREAD are mutually exclusive.")
  endif()
  if(GPBT_SANITIZER_ADDRESS AND GPBT_SANITIZER_MEMORY)
    gpbt_log(FATAL "GPBT_SANITIZER_ADDRESS and GPBT_SANITIZER_MEMORY are mutually exclusive.")
  endif()
  if(GPBT_SANITIZER_THREAD AND GPBT_SANITIZER_MEMORY)
    gpbt_log(FATAL "GPBT_SANITIZER_THREAD and GPBT_SANITIZER_MEMORY are mutually exclusive.")
  endif()
endfunction()

# @brief Orchestrator called from gpbt_endTarget. Invokes both the compiler and linker
#        flag functions so each target receives consistent compile+link flags.
function(gpbt_applyBuildTypeFlags)
  gpbt_checkInTargetDefinition("gpbt_applyBuildTypeFlags")
  gpbt_runOnlyDuringPhase("CONFIGURATION")
  gpbt_applyCompileFlags()
  gpbt_applyLinkerFlags()
endfunction()

# @brief Get the configurations compiled with link-time optimization, as a $<CONFIG:...> argument.
# @param[out] outConfigs "Profile,Shipping", or "Shipping" when a sanitizer instruments the Profile build.
function(gpbt_getLTOConfigs outConfigs)
  if(GPBT_SANITIZER_ADDRESS OR GPBT_SANITIZER_THREAD OR GPBT_SANITIZER_MEMORY OR GPBT_SANITIZER_UNDEFINED_BEHAVIOR)
    set(${outConfigs} "Shipping" PARENT_SCOPE)
  else()
    set(${outConfigs} "Profile,Shipping" PARENT_SCOPE)
  endif()
endfunction()

# @brief Apply the flags that every binary of the build must share: modules, tests and thirdparty sources.
# @remarks Called by gpbt_startBuildTool(). Directory-level flags are inherited by the targets created afterwards.
function(gpbt_applyGlobalFlags)
  if(GPBT_IS_MONOLITHIC)
    add_compile_definitions(GP_IS_MONOLITHIC=1)
  endif()

  if(GPBT_ENABLE_AVX2)
    if(NOT CMAKE_SYSTEM_PROCESSOR MATCHES "^(AMD64|amd64|x86_64)$" OR CMAKE_OSX_ARCHITECTURES MATCHES "arm64")
      gpbt_log(WARNING "GPBT_ENABLE_AVX2 is ignored: the target processor '${CMAKE_SYSTEM_PROCESSOR}' is not x64.")
    elseif(MSVC)
      add_compile_options("$<$<COMPILE_LANGUAGE:C,CXX>:/arch:AVX2>")
    else()
      add_compile_options("$<$<COMPILE_LANGUAGE:C,CXX>:-march=x86-64-v3>")
    endif()
  endif()

  # Test executables can link ThinLTO static modules too, which needs lld.
  if(CMAKE_CXX_COMPILER_ID MATCHES "Clang" AND NOT MSVC AND NOT APPLE)
    add_link_options("-fuse-ld=lld")
  endif()

  gpbt_applySanitizers()
endfunction()

# @brief Copy the AddressSanitizer runtime next to the executables, which cannot start without it on Windows.
# @param[in] runtime Path of the DLL. Nothing happens when it does not exist.
function(gpbt_copyAddressSanitizerRuntime runtime)
  if(NOT EXISTS "${runtime}")
    return()
  endif()
  set(_directories "${CMAKE_RUNTIME_OUTPUT_DIRECTORY}")
  foreach(_config IN LISTS CMAKE_CONFIGURATION_TYPES)
    string(TOUPPER "${_config}" _config)
    list(APPEND _directories "${CMAKE_RUNTIME_OUTPUT_DIRECTORY_${_config}}")
  endforeach()
  foreach(_directory IN LISTS _directories)
    if(_directory)
      file(COPY "${runtime}" DESTINATION "${_directory}")
    endif()
  endforeach()
endfunction()

# @brief Link the AddressSanitizer runtime of Clang-CL and place its DLL next to the executables.
# @remarks CMake calls the linker itself on Windows, so the compiler driver has no chance to add the runtime.
#          MSVC does not need this: its object files name the runtime they require.
function(gpbt_linkClangClAddressSanitizer)
  if(CMAKE_BUILD_TYPE STREQUAL "Debug")
    gpbt_log(FATAL "GPBT_SANITIZER_ADDRESS: Clang-CL cannot combine AddressSanitizer with the debug runtime library (/MDd). Use the Development configuration, or MSVC.")
  endif()

  execute_process(
    COMMAND "${CMAKE_CXX_COMPILER}" /clang:-print-resource-dir
    OUTPUT_VARIABLE _resourceDir OUTPUT_STRIP_TRAILING_WHITESPACE ERROR_QUIET
  )
  file(TO_CMAKE_PATH "${_resourceDir}/lib/windows" _runtimeDir)
  set(_runtime "${_runtimeDir}/clang_rt.asan_dynamic-x86_64")
  set(_thunk "${_runtimeDir}/clang_rt.asan_dynamic_runtime_thunk-x86_64.lib")
  if(NOT EXISTS "${_runtime}.dll" OR NOT EXISTS "${_thunk}")
    gpbt_log(FATAL "GPBT_SANITIZER_ADDRESS: the x64 AddressSanitizer runtime of Clang-CL was not found in '${_runtimeDir}'.")
  endif()

  foreach(_option IN ITEMS "${_runtime}.lib" "${_thunk}" "/WHOLEARCHIVE:${_thunk}")
    add_link_options("$<$<NOT:$<CONFIG:Shipping>>:${_option}>")
  endforeach()

  gpbt_copyAddressSanitizerRuntime("${_runtime}.dll")
endfunction()

# @brief Instrument every target with the enabled sanitizers, in all configurations except Shipping.
# @remarks The executable must be instrumented too: it is what loads the sanitizer runtime.
function(gpbt_applySanitizers)
  gpbt_validateSanitizerOptions()

  set(_sanitizers "")
  if(GPBT_SANITIZER_ADDRESS)
    list(APPEND _sanitizers "address")
  endif()

  if(MSVC)
    foreach(_name IN ITEMS THREAD MEMORY UNDEFINED_BEHAVIOR)
      if(GPBT_SANITIZER_${_name})
        gpbt_log(WARNING "GPBT_SANITIZER_${_name} is not supported on Windows. This option will be ignored.")
      endif()
    endforeach()
  else()
    if(GPBT_SANITIZER_THREAD)
      list(APPEND _sanitizers "thread")
    endif()
    if(GPBT_SANITIZER_UNDEFINED_BEHAVIOR)
      list(APPEND _sanitizers "undefined")
    endif()
    if(GPBT_SANITIZER_MEMORY)
      if(APPLE OR CMAKE_CXX_COMPILER_ID STREQUAL "GNU")
        gpbt_log(WARNING "GPBT_SANITIZER_MEMORY (MSan) requires Clang and an instrumented libc, which excludes GCC and macOS. This option will be ignored.")
      else()
        list(APPEND _sanitizers "memory")
      endif()
    endif()
  endif()

  if(NOT _sanitizers)
    return()
  endif()

  foreach(_sanitizer IN LISTS _sanitizers)
    add_compile_options("$<$<AND:$<NOT:$<CONFIG:Shipping>>,$<COMPILE_LANGUAGE:C,CXX>>:-fsanitize=${_sanitizer}>")
    if(NOT MSVC)
      add_link_options("$<$<NOT:$<CONFIG:Shipping>>:-fsanitize=${_sanitizer}>")
    endif()
  endforeach()

  if(MSVC)
    add_link_options("$<$<NOT:$<CONFIG:Shipping>>:/INCREMENTAL:NO>")
    if(CMAKE_CXX_COMPILER_ID MATCHES "Clang")
      gpbt_linkClangClAddressSanitizer()
    else()
      # MSVC keeps the runtime next to the compiler, which is in PATH only inside a developer prompt.
      cmake_path(GET CMAKE_CXX_COMPILER PARENT_PATH _runtimeDir)
      gpbt_copyAddressSanitizerRuntime("${_runtimeDir}/clang_rt.asan_dynamic-x86_64.dll")
    endif()
  else()
    add_compile_options("$<$<AND:$<NOT:$<CONFIG:Shipping>>,$<COMPILE_LANGUAGE:C,CXX>>:-fno-omit-frame-pointer>")
  endif()
endfunction()
