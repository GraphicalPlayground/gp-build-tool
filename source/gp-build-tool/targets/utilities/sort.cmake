# Copyright (c) - Graphical Playground. All rights reserved.
# For more information, see https://graphical-playground.com/legal
# mailto:support AT graphical-playground DOT com

include_guard(GLOBAL)

include(gp-build-tool/utilities/properties)
include(gp-build-tool/utilities/logger)
include(gp-build-tool/targets/utilities/target-props)

# @brief Sort the registered targets so that each one comes after the targets it links.
#        It uses Kahn's algorithm (iterative BFS): a node is promoted to the sorted list only once all its registered
#        dependencies are already sorted. Targets remaining after the loop indicate a cycle.
# @param[out] outSortedList The output variable where the sorted list of targets will be stored.
# @remarks DYNAMIC dependencies are loaded at runtime, so they may point back at their host: they are honored when
#          possible and ignored when they are all that blocks the sort.
function(gpbt_sortTargets outSortedList)
  gpbt_getProperty(GPBT_TARGETS unsorted)
  set(sorted "")
  gpbt_log(VERBOSE "Initial unsorted list: ${unsorted}")

  # Clean names of the registered dependencies. Libraries that are not GP targets do not take part in the sort.
  foreach(target IN LISTS unsorted)
    gpbt_pushScope("${target}")
    gpbt_getScopedProperty(_targetPublicDependencies publicDependencies)
    gpbt_getScopedProperty(_targetInternalDependencies internalDependencies)
    gpbt_getScopedProperty(_targetPrivateDependencies privateDependencies)
    gpbt_getScopedProperty(_targetDynamicDependencies dynamicDependencies)
    gpbt_popScope()

    set(linked_${target} "")
    foreach(dependency IN LISTS publicDependencies internalDependencies privateDependencies)
      gpbt_getRegisteredDependency("${dependency}" cleanDependency)
      list(APPEND linked_${target} ${cleanDependency})
    endforeach()
    set(dynamic_${target} "")
    foreach(dependency IN LISTS dynamicDependencies)
      gpbt_getRegisteredDependency("${dependency}" cleanDependency)
      list(APPEND dynamic_${target} ${cleanDependency})
    endforeach()
  endforeach()

  set(honorDynamic TRUE)
  while(unsorted)
    set(progressMade FALSE)
    set(nextUnsorted "")

    foreach(target IN LISTS unsorted)
      set(blockers ${linked_${target}})
      if(honorDynamic)
        list(APPEND blockers ${dynamic_${target}})
      endif()
      if(sorted)
        list(REMOVE_ITEM blockers ${sorted})
      endif()

      if(blockers)
        list(APPEND nextUnsorted ${target})
      else()
        list(APPEND sorted ${target})
        set(progressMade TRUE)
        # One target is enough to unblock a runtime cycle.
        set(honorDynamic TRUE)
      endif()
    endforeach()

    set(unsorted ${nextUnsorted})
    if(NOT progressMade)
      if(NOT honorDynamic)
        gpbt_log(FATAL "Circular dependency detected! The following targets form an infinite dependency loop and cannot be ordered: ${unsorted}")
        break()
      endif()
      set(honorDynamic FALSE)
    endif()
  endwhile()

  gpbt_log(VERBOSE "Final sorted list: ${sorted}")
  set(${outSortedList} "${sorted}" PARENT_SCOPE)
endfunction()

# @brief Warn about every dependency that is neither a registered target nor recognizable as an external library.
# @remarks CMake would silently pass such a name to the linker, which hides typos until link time.
#          Must run after thirdparty resolution, once the targets of the packages exist.
function(gpbt_checkUnknownDependencies)
  gpbt_getProperty(GPBT_TARGETS registeredTargets)
  foreach(target IN LISTS registeredTargets)
    gpbt_pushScope("${target}")
    gpbt_getScopedProperty(_targetName targetName)
    foreach(visibility IN ITEMS Public Internal Private Dynamic)
      gpbt_getScopedProperty(_target${visibility}Dependencies dependencies)
      foreach(dependency IN LISTS dependencies)
        gpbt_getRegisteredDependency("${dependency}" cleanDependency)
        # CMake itself reports a missing target when the name contains "::".
        if(cleanDependency OR TARGET "${dependency}" OR IS_ABSOLUTE "${dependency}"
           OR "${dependency}" MATCHES "::|\\$<|^-|\\.(lib|a|so|dylib|tbd|framework)$")
          continue()
        endif()
        gpbt_log(WARNING "Target '${targetName}' depends on '${dependency}', which is not a registered target. Check for a typo or a missing module. For a system library, use a thirdparty package or its full file name.")
      endforeach()
    endforeach()
    gpbt_popScope()
  endforeach()
endfunction()
