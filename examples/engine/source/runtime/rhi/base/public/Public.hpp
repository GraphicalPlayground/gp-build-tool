// Copyright (c) - Graphical Playground. All rights reserved.
// For more information, see https://graphical-playground.com/legal
// mailto:support AT graphical-playground DOT com

#pragma once

// A module exports what it marks with its API macro. Every other symbol stays hidden, on every platform.
#if GP_IS_MONOLITHIC
    #define GP_RHI_BASE_API
#elif defined(_WIN32)
    #if defined(GP_RHI_BASE_EXPORTS)
        #define GP_RHI_BASE_API __declspec(dllexport)
    #else
        #define GP_RHI_BASE_API __declspec(dllimport)
    #endif
#else
    #define GP_RHI_BASE_API __attribute__((visibility("default")))
#endif

namespace gp::rhi
{

/// @brief Returns the name of the module that implements the default rendering backend.
[[nodiscard]] GP_RHI_BASE_API const char* getDefaultBackendName() noexcept;

}   // namespace gp::rhi
