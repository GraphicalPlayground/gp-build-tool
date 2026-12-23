# Copyright (c) - Graphical Playground. All rights reserved.
# For more information, see https://graphical-playground.com/legal
# mailto:support AT graphical-playground DOT com

include_guard(GLOBAL)

include(gp-build-tool/linkers/default)

# @brief MSVC link.exe linker flag specialization of gpbt_applyLinkerFlags.
#
# Applies to: MSVC toolchain on Windows (link.exe invoked by cl.exe).
#
# Flag contract
#   /DEBUG                 – Write the PDB that profilers read (Profile). It turns /OPT:REF and /OPT:ICF off
#                            unless they are given explicitly.
#   /LTCG                  – Link-Time Code Generation; required to pair with /GL in msvc.cmake (Profile, Shipping)
#   /OPT:REF               – Remove unreferenced functions and data (Profile, Shipping; requires /Gy in compile step)
#   /OPT:ICF               – Identical COMDAT folding: merge duplicate function bodies (Profile, Shipping)
#
# Note: /LTCG must pair with /GL (Whole-Program Optimization) set in msvc.cmake.
#       The LTO coupling here uses _targetLTOFlag but MSVC uses a different mechanism
#       (/GL at compile + /LTCG at link) so we apply /LTCG directly rather than re-using the flag.
function(gpbt_applyLinkerFlags)
  gpbt_checkInTargetDefinition("gpbt_applyLinkerFlags")
  gpbt_runOnlyDuringPhase("CONFIGURATION")

  gpbt_getLTOConfigs(ltoConfigs)
  gpbt_appendScopedProperty(_targetPrivateLinkOptions
    "$<$<CONFIG:Profile>:/DEBUG>"
    "$<$<AND:$<CONFIG:${ltoConfigs}>,$<CXX_COMPILER_ID:MSVC>>:/LTCG>"
    "$<$<CONFIG:Profile,Shipping>:/OPT:REF>"
    "$<$<CONFIG:Profile,Shipping>:/OPT:ICF>"
  )
endfunction()
