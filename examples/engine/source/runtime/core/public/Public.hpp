// Copyright (c) - Graphical Playground. All rights reserved.
// For more information, see https://graphical-playground.com/legal
// mailto:support AT graphical-playground DOT com

#pragma once

// A module exports what it marks with its API macro. Every other symbol stays hidden, on every platform.
#if GP_IS_MONOLITHIC
    #define GP_CORE_API
#elif defined(_WIN32)
    #if defined(GP_CORE_EXPORTS)
        #define GP_CORE_API __declspec(dllexport)
    #else
        #define GP_CORE_API __declspec(dllimport)
    #endif
#else
    #define GP_CORE_API __attribute__((visibility("default")))
#endif

namespace gp::core
{

/// @brief Clamps a value to the [low, high] range.
[[nodiscard]] GP_CORE_API int clamp(int value, int low, int high) noexcept;

}   // namespace gp::core
