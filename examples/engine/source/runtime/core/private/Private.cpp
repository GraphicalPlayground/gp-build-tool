// Copyright (c) - Graphical Playground. All rights reserved.
// For more information, see https://graphical-playground.com/legal
// mailto:support AT graphical-playground DOT com

#include <Public.hpp>

namespace gp::core
{

int clamp(const int value, const int low, const int high) noexcept
{
    return value < low ? low : (value > high ? high : value);
}

}   // namespace gp::core
