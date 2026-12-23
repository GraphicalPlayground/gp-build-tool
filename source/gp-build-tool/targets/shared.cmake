# Copyright (c) - Graphical Playground. All rights reserved.
# For more information, see https://graphical-playground.com/legal
# mailto:support AT graphical-playground DOT com

include_guard(GLOBAL)

include(gp-build-tool/utilities/properties)
include(gp-build-tool/utilities/strings)
include(gp-build-tool/utilities/logger)
include(gp-build-tool/targets/utilities/target-props)

macro(gpbt_applyTargetProperties)
  gpbt_checkInTargetDefinition("gpbt_applyTargetProperties")
  gpbt_runOnlyDuringPhase("CONFIGURATION")

  # Convert the clean name to uppercase for the export macro definition (e.g. GP_CORE_EXPORTS).
  string(TOUPPER "${targetCleanName}" targetCleanNameUpper)

  gpbt_log(INFO "Applying properties for target: ${targetName} (Type: ${targetType})")

  # CXX_VISIBILITY_PRESET is set to hidden to match the -fvisibility=hidden compiler flag
  # applied by the GCC/Clang compiler modules. VISIBILITY_INLINES_HIDDEN is kept OFF here
  # because the compiler modules already handle it via -fvisibility-inlines-hidden.
  set_target_properties(${targetExportName} PROPERTIES
    OUTPUT_NAME "${targetOutputName}"
    EXPORT_NAME "${targetCleanName}"
    DEFINE_SYMBOL "GP_${targetCleanNameUpper}_EXPORTS"
    CXX_VISIBILITY_PRESET hidden
    VISIBILITY_INLINES_HIDDEN ON
    POSITION_INDEPENDENT_CODE ON
    FOLDER "${targetCustomFolder}"
  )

  # Exporting everything hides missing API macros until a build on another platform, and exports symbols such as
  # operator new that replace the ones of every dependent. It stays the default because projects can rely on both.
  if(WIN32 AND targetIsBuildShared AND GPBT_WINDOWS_EXPORT_ALL_SYMBOLS)
    set_target_properties(${targetExportName} PROPERTIES WINDOWS_EXPORT_ALL_SYMBOLS ON)
  endif()

  # Installed binaries find the shared libraries of the package without LD_LIBRARY_PATH.
  if(NOT DEFINED CMAKE_INSTALL_RPATH)
    if(APPLE)
      set_target_properties(${targetExportName} PROPERTIES INSTALL_RPATH "@loader_path/../lib")
    elseif(UNIX)
      set_target_properties(${targetExportName} PROPERTIES INSTALL_RPATH "$ORIGIN/../lib")
    endif()
  endif()

  if(targetEnableUnityBuild)
    set_target_properties(${targetExportName} PROPERTIES
      UNITY_BUILD ON
      UNITY_BUILD_BATCH_SIZE 16
    )
    gpbt_log(VERBOSE "Enabled Unity Build for target ${targetName} with batch size 16")
  endif()
endmacro()

macro(gpbt_applyIncludeDirectories)
  gpbt_checkInTargetDefinition("gpbt_applyIncludeDirectories")
  gpbt_runOnlyDuringPhase("CONFIGURATION")

  target_include_directories(${targetExportName}
    PUBLIC
      $<BUILD_INTERFACE:${targetPublicIncludeDirectories}>
      $<INSTALL_INTERFACE:include/${targetName}>
    PRIVATE
      ${targetPrivateIncludeDirectories}
      ${targetInternalIncludeDirectories} # TODO: INTERNAL include dirs need cross-module visibility semantics.
  )
endmacro()

macro(gpbt_applyPreCompiledHeaders)
  gpbt_checkInTargetDefinition("gpbt_applyPreCompiledHeaders")
  gpbt_runOnlyDuringPhase("CONFIGURATION")

  list(LENGTH targetPreCompiledHeaders numPCH)
  if(numPCH GREATER 0)
    target_precompile_headers(${targetExportName} PRIVATE ${targetPreCompiledHeaders})
    gpbt_log(VERBOSE "Added precompiled headers to target ${targetName}")
  endif()
endmacro()

macro(gpbt_applyCompileDefinitions)
  gpbt_checkInTargetDefinition("gpbt_applyCompileDefinitions")
  gpbt_runOnlyDuringPhase("CONFIGURATION")

  list(LENGTH targetPublicCompileDefinitions numPublicDefs)
  if(numPublicDefs GREATER 0)
    target_compile_definitions(${targetExportName} PUBLIC ${targetPublicCompileDefinitions})
    gpbt_log(VERBOSE "Added ${numPublicDefs} public compile definitions to target ${targetName}")
  endif()

  # INTERNAL definitions are propagated between modules but not to end-user consumers.
  # They are mapped to PRIVATE at the CMake level for now; cross-module propagation
  # will be handled by the INTERNAL include directory mechanism when implemented.
  list(LENGTH targetInternalCompileDefinitions numInternalDefs)
  if(numInternalDefs GREATER 0)
    target_compile_definitions(${targetExportName} PRIVATE ${targetInternalCompileDefinitions})
    gpbt_log(VERBOSE "Added ${numInternalDefs} internal compile definitions to target ${targetName}")
  endif()

  list(LENGTH targetPrivateCompileDefinitions numPrivateDefs)
  if(numPrivateDefs GREATER 0)
    target_compile_definitions(${targetExportName} PRIVATE ${targetPrivateCompileDefinitions})
    gpbt_log(VERBOSE "Added ${numPrivateDefs} private compile definitions to target ${targetName}")
  endif()
endmacro()

macro(gpbt_applyCompileFeatures)
  gpbt_checkInTargetDefinition("gpbt_applyCompileFeatures")
  gpbt_runOnlyDuringPhase("CONFIGURATION")

  target_compile_features(${targetExportName} PUBLIC cxx_std_23)
  gpbt_log(VERBOSE "Enforced C++23 standard for target ${targetName}")
endmacro()

macro(gpbt_applyCompileOptions)
  gpbt_checkInTargetDefinition("gpbt_applyCompileOptions")
  gpbt_runOnlyDuringPhase("CONFIGURATION")

  list(LENGTH targetPublicCompileOptions numPublicOpts)
  if(numPublicOpts GREATER 0)
    target_compile_options(${targetExportName} PUBLIC ${targetPublicCompileOptions})
    gpbt_log(VERBOSE "Added ${numPublicOpts} public compile options to target ${targetName}")
  endif()

  list(LENGTH targetInternalCompileOptions numInternalOpts)
  if(numInternalOpts GREATER 0)
    target_compile_options(${targetExportName} PRIVATE ${targetInternalCompileOptions})
    gpbt_log(VERBOSE "Added ${numInternalOpts} internal compile options to target ${targetName}")
  endif()

  list(LENGTH targetPrivateCompileOptions numPrivateOpts)
  if(numPrivateOpts GREATER 0)
    target_compile_options(${targetExportName} PRIVATE ${targetPrivateCompileOptions})
    gpbt_log(VERBOSE "Added ${numPrivateOpts} private compile options to target ${targetName}")
  endif()
endmacro()

macro(gpbt_applyLinkOptions)
  gpbt_checkInTargetDefinition("gpbt_applyLinkOptions")
  gpbt_runOnlyDuringPhase("CONFIGURATION")

  list(LENGTH targetPublicLinkOptions numPublicOpts)
  if(numPublicOpts GREATER 0)
    target_link_options(${targetExportName} PUBLIC ${targetPublicLinkOptions})
    gpbt_log(VERBOSE "Added ${numPublicOpts} public link options to target ${targetName}")
  endif()

  list(LENGTH targetInternalLinkOptions numInternalOpts)
  if(numInternalOpts GREATER 0)
    target_link_options(${targetExportName} PRIVATE ${targetInternalLinkOptions})
    gpbt_log(VERBOSE "Added ${numInternalOpts} internal link options to target ${targetName}")
  endif()

  list(LENGTH targetPrivateLinkOptions numPrivateOpts)
  if(numPrivateOpts GREATER 0)
    target_link_options(${targetExportName} PRIVATE ${targetPrivateLinkOptions})
    gpbt_log(VERBOSE "Added ${numPrivateOpts} private link options to target ${targetName}")
  endif()
endmacro()

# @brief Keep thirdparty targets out of the install export set, which does not contain them.
# @param[in,out] listName Name of the list of resolved dependencies.
# @remarks A static library exports its private dependencies, so CMake would otherwise refuse to generate the build.
function(gpbt_hideThirdpartyFromExport listName)
  list(TRANSFORM ${listName} REPLACE "^(gp::thirdparty::.+)$" "$<BUILD_INTERFACE:\\1>")
  set(${listName} "${${listName}}" PARENT_SCOPE)
endfunction()

# @brief Attach the modules that an executable loads at runtime.
# @param[in] executable The CMake executable target.
# @param[in] ... Dependencies of the executable, from which the dependency graph is followed.
# @remarks Modular builds only build these modules together with the executable, so it never loads an outdated library.
#          Monolithic builds link them, and link every static module whole: nothing references the objects that
#          register a module, so the linker would drop them.
# @remarks They are attached to the executable and not to the module that declares them, because a runtime module
#          usually links that same module, and CMake rejects the resulting cycle.
function(gpbt_attachRuntimeDependencies executable)
  set(pending "")
  foreach(dependency IN LISTS ARGN)
    gpbt_getRegisteredDependency("${dependency}" cleanDependency)
    list(APPEND pending ${cleanDependency})
  endforeach()
  set(visited "")
  set(runtimeModules "")
  set(staticModules "")

  while(pending)
    list(POP_FRONT pending module)
    if(module IN_LIST visited)
      continue()
    endif()
    list(APPEND visited "${module}")

    gpbt_pushScope("${module}")
    gpbt_getScopedProperty(_targetType moduleType)
    gpbt_getScopedProperty(_targetIsHeaderOnly isHeaderOnly)
    gpbt_getScopedProperty(_targetIsBuildShared isShared)
    if(moduleType STREQUAL "module" AND NOT isHeaderOnly AND NOT isShared)
      list(APPEND staticModules "gp_${module}")
    endif()
    foreach(visibility IN ITEMS Public Internal Private Dynamic)
      gpbt_getScopedProperty(_target${visibility}Dependencies dependencies)
      foreach(dependency IN LISTS dependencies)
        gpbt_getRegisteredDependency("${dependency}" cleanDependency)
        if(NOT cleanDependency)
          continue()
        endif()
        list(APPEND pending "${cleanDependency}")
        if(visibility STREQUAL "Dynamic")
          list(APPEND runtimeModules "${cleanDependency}")
        endif()
      endforeach()
    endforeach()
    gpbt_popScope()
  endwhile()

  list(REMOVE_DUPLICATES runtimeModules)
  foreach(module IN LISTS runtimeModules)
    gpbt_pushScope("${module}")
    gpbt_getScopedProperty(_targetType moduleType)
    gpbt_popScope()
    if(NOT moduleType STREQUAL "module")
      continue()
    endif()
    if(GPBT_IS_MONOLITHIC AND "gp_${module}" IN_LIST staticModules)
      target_link_libraries(${executable} PRIVATE "gp_${module}")
    else()
      add_dependencies(${executable} "gp_${module}")
    endif()
  endforeach()

  if(GPBT_IS_MONOLITHIC AND staticModules)
    list(JOIN staticModules "," staticModules)
    set_property(TARGET ${executable} PROPERTY LINK_LIBRARY_OVERRIDE "WHOLE_ARCHIVE,${staticModules}")
  endif()
endfunction()

macro(gpbt_applyDependencies)
  gpbt_checkInTargetDefinition("gpbt_applyDependencies")
  gpbt_runOnlyDuringPhase("CONFIGURATION")

  gpbt_resolveDependencyList(targetPublicDependencies resolvedPublicDependencies)
  list(LENGTH resolvedPublicDependencies numPublicDeps)
  if(numPublicDeps GREATER 0)
    target_link_libraries(${targetExportName} PUBLIC ${resolvedPublicDependencies})
    gpbt_log(VERBOSE "Linked ${numPublicDeps} public dependencies to target ${targetName}")
  endif()

  # INTERNAL dependencies: linked privately here; cross-module header access is handled
  # by the INTERNAL include directories (TODO: implement propagation mechanism).
  gpbt_resolveDependencyList(targetInternalDependencies resolvedInternalDependencies)
  gpbt_hideThirdpartyFromExport(resolvedInternalDependencies)
  list(LENGTH resolvedInternalDependencies numInternalDeps)
  if(numInternalDeps GREATER 0)
    target_link_libraries(${targetExportName} PRIVATE ${resolvedInternalDependencies})
    gpbt_log(VERBOSE "Linked ${numInternalDeps} internal dependencies to target ${targetName}")
  endif()

  gpbt_resolveDependencyList(targetPrivateDependencies resolvedPrivateDependencies)
  gpbt_hideThirdpartyFromExport(resolvedPrivateDependencies)
  list(LENGTH resolvedPrivateDependencies numPrivateDeps)
  if(numPrivateDeps GREATER 0)
    target_link_libraries(${targetExportName} PRIVATE ${resolvedPrivateDependencies})
    gpbt_log(VERBOSE "Linked ${numPrivateDeps} private dependencies to target ${targetName}")
  endif()

  # DYNAMIC dependencies: not linked here. They represent modules loaded at runtime via dlopen/LoadLibrary, which
  # gpbt_attachRuntimeDependencies() attaches to the executables.
  # TODO: Generate a header with symbol paths for each dynamic dependency.
  list(LENGTH targetDynamicDependencies numDynamicDeps)
  if(numDynamicDeps GREATER 0)
    gpbt_log(VERBOSE "Target ${targetName} has ${numDynamicDeps} dynamic (runtime-loaded) dependencies: ${targetDynamicDependencies}")
  endif()
endmacro()

macro(gpbt_applyTargetInstallation)
  gpbt_checkInTargetDefinition("gpbt_applyTargetInstallation")
  gpbt_runOnlyDuringPhase("CONFIGURATION")

  # GPBT_INSTALL_EXPORT_NAME is set in config.cmake and defaults to "GPTargets".
  install(TARGETS ${targetExportName}
    EXPORT "${GPBT_INSTALL_EXPORT_NAME}"
    RUNTIME DESTINATION bin
    LIBRARY DESTINATION lib
    ARCHIVE DESTINATION lib
    INCLUDES DESTINATION include
  )

  # Install public headers; iterate over the list variable (not its expansion).
  foreach(_dir IN LISTS targetPublicIncludeDirectories)
    if(EXISTS "${_dir}")
      install(DIRECTORY "${_dir}/"
        DESTINATION "include/${targetName}"
        FILES_MATCHING
          PATTERN "*.h"
          PATTERN "*.hpp"
          PATTERN "*.hh"
          PATTERN "*.hxx"
      )
    endif()
  endforeach()

  gpbt_log(VERBOSE "Setup installation rules for target ${targetName}")
endmacro()
