# Copyright (c) - Graphical Playground. All rights reserved.
# For more information, see https://graphical-playground.com/legal
# mailto:support AT graphical-playground DOT com

include_guard(GLOBAL)

include(gp-build-tool/linkers/default)

# @brief GNU ld linker flag specialization of gpbt_applyLinkerFlags.
#
# Applies to: GCC + ld.bfd / gold on Linux.
#
# Flag contract
#   --gc-sections          – prune unreferenced code/data sections (all configs)
#   -O3                    – link-time optimization level (Profile, Shipping)
#   --as-needed            – only pull in libraries with unresolved references (Profile, Shipping)
#   <LTO flag>             – mirrors the -flto=auto compile flag set by gcc.cmake (Profile, Shipping)
function(gpbt_applyLinkerFlags)
  gpbt_checkInTargetDefinition("gpbt_applyLinkerFlags")
  gpbt_runOnlyDuringPhase("CONFIGURATION")

  gpbt_getScopedProperty(_targetLTOFlag ltoFlag)

  gpbt_appendScopedProperty(_targetPrivateLinkOptions
    # All configurations: prune dead code sections (pairs with -ffunction/data-sections)
    "-Wl,--gc-sections"

    # Profile, Shipping: link-time optimization and symbol pruning
    "$<$<CONFIG:Profile,Shipping>:-Wl,-O3>"
    "$<$<CONFIG:Profile,Shipping>:-Wl,--as-needed>"
    # Pass the LTO flag at link time to activate the LTO plugin (set by compiler file).
    "${ltoFlag}"
  )
endfunction()
