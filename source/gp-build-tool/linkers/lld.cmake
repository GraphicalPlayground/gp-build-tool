# Copyright (c) - Graphical Playground. All rights reserved.
# For more information, see https://graphical-playground.com/legal
# mailto:support AT graphical-playground DOT com

include_guard(GLOBAL)

include(gp-build-tool/linkers/default)

# @brief LLVM lld linker flag specialization of gpbt_applyLinkerFlags.
#
# Applies to: Clang + lld on Linux/Android (selected via -fuse-ld=lld).
# lld is required for ThinLTO (-flto=thin) and -fwhole-program-vtables.
#
# Flag contract (ELF targets, Linux, Android)
#   --gc-sections          – prune unreferenced code/data sections (Profile, Shipping)
#   -O3                    – link-time optimization level (Profile, Shipping)
#   --as-needed            – only pull in libraries with unresolved references (Profile, Shipping)
#   <LTO flag>             – mirrors the -flto=thin compile flag set by clang.cmake (Profile, Shipping)
#
# Note: -fuse-ld=lld itself is set for every target by gpbt_applyGlobalFlags().
function(gpbt_applyLinkerFlags)
  gpbt_checkInTargetDefinition("gpbt_applyLinkerFlags")
  gpbt_runOnlyDuringPhase("CONFIGURATION")

  gpbt_getScopedProperty(_targetLTOFlag ltoFlag)

  gpbt_appendScopedProperty(_targetPrivateLinkOptions
    # ELF Profile and Shipping flags: dead-strip + LTO
    "$<$<AND:$<NOT:$<PLATFORM_ID:Darwin>>,$<CONFIG:Profile,Shipping>>:-Wl,--gc-sections>"
    "$<$<AND:$<NOT:$<PLATFORM_ID:Darwin>>,$<CONFIG:Profile,Shipping>>:-Wl,-O3>"
    "$<$<AND:$<NOT:$<PLATFORM_ID:Darwin>>,$<CONFIG:Profile,Shipping>>:-Wl,--as-needed>"
    "$<$<AND:$<NOT:$<PLATFORM_ID:Darwin>>,$<BOOL:${ltoFlag}>>:${ltoFlag}>"
  )
endfunction()
