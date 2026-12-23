# Copyright (c) - Graphical Playground. All rights reserved.
# For more information, see https://graphical-playground.com/legal
# mailto:support AT graphical-playground DOT com

include_guard(GLOBAL)

# @brief Create the benchmark executable of a registered GPBT module.
# @param[in] cleanName The clean (snake_case) name of the module to benchmark.
# @remarks Sources are globbed recursively from <targetLocation>/benchmarks/.
#          Must run after gpbt_applyBuildTypeFlags(), so that the module's flags are complete.
#          No-op during the REGISTRATION phase, when the framework is NONE, or when no source exists.
function(gpbt_generateBenchmarkTarget cleanName)
  gpbt_runOnlyDuringPhase("CONFIGURATION")

  gpbt_getBenchmarkFramework("${cleanName}" _framework)
  if(_framework STREQUAL "NONE")
    return()
  endif()

  gpbt_pushScope("${cleanName}")
  gpbt_getScopedProperty(_targetExportName _mainExportName)
  gpbt_getScopedProperty(_targetLocation _location)
  gpbt_getScopedProperty(_targetOutputName _outputName)
  gpbt_getScopedProperty(_targetCustomFolder _folder)
  gpbt_getScopedProperty(_targetBenchmarksWhitebox _whitebox)
  gpbt_getScopedProperty(_targetBenchmarkDependencies _benchmarkDeps)
  gpbt_getScopedProperty(_targetPrivateIncludeDirectories _privIncludes)
  gpbt_getScopedProperty(_targetInternalIncludeDirectories _intIncludes)
  gpbt_getScopedProperty(_targetPrivateDependencies _privDeps)
  gpbt_getScopedProperty(_targetInternalDependencies _intDeps)
  gpbt_getScopedProperty(_targetPrivateCompileDefinitions _privDefs)
  gpbt_getScopedProperty(_targetInternalCompileDefinitions _intDefs)
  gpbt_getScopedProperty(_targetPrivateCompileOptions _privOptions)
  gpbt_getScopedProperty(_targetInternalCompileOptions _intOptions)
  gpbt_getScopedProperty(_targetPrivateLinkOptions _privLinkOptions)
  gpbt_getScopedProperty(_targetInternalLinkOptions _intLinkOptions)
  gpbt_popScope()

  set(_extraArgs "")
  if(GPBT_CONFIGURE_DEPENDS)
    list(APPEND _extraArgs CONFIGURE_DEPENDS)
  endif()

  file(GLOB_RECURSE _sources ${_extraArgs}
    "${_location}/benchmarks/*.cpp"
    "${_location}/benchmarks/*.cxx"
    "${_location}/benchmarks/*.cc"
    "${_location}/benchmarks/*.c"
  )
  if(NOT _sources)
    gpbt_log(VERBOSE "Benchmarking: no sources in '${_location}/benchmarks/' for '${cleanName}', skipping benchmark target")
    return()
  endif()

  set(_exportName "gp_${cleanName}_benchmarks")
  add_executable(${_exportName} ${_sources})
  set_target_properties(${_exportName} PROPERTIES
    OUTPUT_NAME     "${_outputName}-benchmarks"
    CXX_STANDARD    23
    CXX_STANDARD_REQUIRED ON
    CXX_EXTENSIONS  OFF
    CXX_VISIBILITY_PRESET hidden
    VISIBILITY_INLINES_HIDDEN ON
    POSITION_INDEPENDENT_CODE ON
    FOLDER          "benchmarks/${_folder}"
  )

  # Header code is compiled into the benchmark itself, so it needs the module's own flags and definitions:
  # with others, inline math or containers would be measured as code the engine never runs.
  # PUBLIC ones come from linking the module.
  target_compile_definitions(${_exportName} PRIVATE ${_intDefs} ${_privDefs})
  target_compile_options(${_exportName} PRIVATE ${_intOptions} ${_privOptions})
  target_link_options(${_exportName} PRIVATE ${_intLinkOptions} ${_privLinkOptions})

  target_link_libraries(${_exportName} PRIVATE ${_mainExportName})

  if(_whitebox)
    target_include_directories(${_exportName} PRIVATE ${_intIncludes} ${_privIncludes})
    set(_whiteboxDeps ${_intDeps} ${_privDeps})
    gpbt_resolveDependencyList(_whiteboxDeps _resolvedWhiteboxDeps)
    target_link_libraries(${_exportName} PRIVATE ${_resolvedWhiteboxDeps})
  endif()

  # Linked before the framework, so that a dependency can supply its own main().
  gpbt_resolveDependencyList(_benchmarkDeps _resolvedBenchmarkDeps)
  target_link_libraries(${_exportName} PRIVATE ${_resolvedBenchmarkDeps})
  gpbt_attachRuntimeDependencies(${_exportName} "${cleanName}" ${_benchmarkDeps})

  if(_framework STREQUAL "GOOGLEBENCHMARK")
    target_link_libraries(${_exportName} PRIVATE gp_thirdparty_googlebenchmark)

    # One iteration of each benchmark: checks that they still run, measures nothing.
    # SkipWithError() does not change the exit code, only the report.
    add_test(
      NAME              "${_exportName}_smoke"
      COMMAND           ${_exportName} --benchmark_min_time=1x
      WORKING_DIRECTORY "$<TARGET_FILE_DIR:${_exportName}>"
    )
    set_tests_properties("${_exportName}_smoke" PROPERTIES
      LABELS "benchmark"
      FAIL_REGULAR_EXPRESSION "ERROR OCCURRED"
    )
  else()
    target_link_libraries(${_exportName} PRIVATE "${GPBT_BENCHMARK_FRAMEWORK_CUSTOM_TARGET}")
  endif()

  if(NOT TARGET gp_all_benchmarks)
    add_custom_target(gp_all_benchmarks)
    set_target_properties(gp_all_benchmarks PROPERTIES FOLDER "benchmarks")
  endif()
  add_dependencies(gp_all_benchmarks ${_exportName})

  gpbt_log(SUCCESS "Created benchmark target '${_exportName}' [${_framework}] for '${cleanName}'")
endfunction()
