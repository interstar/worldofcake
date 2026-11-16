#pragma once

// TimeSlider's snapshot types: what its control runner hands the host's UI thread (Rack module, JUCE
// editor). The shared types (points, commands, events) are in core's WorldOfCakeBridgeTypes.h.
#include "WorldOfCakeBridgeTypes.h"

namespace worldofcake
{
    namespace bridge
    {
        /** One lane: value and target from 0 (bottom) to 1 (top). Views place the lane themselves. */
        struct TimeSliderValueSnapshot
        {
            double value = 0.0;
            double target = 0.0;
            bool moving = false;
            int channel = 1;
            int ccNumber = 0;
            std::string label;
        };

        struct TimeSliderControlSnapshot
        {
            std::uint64_t generation = 0;
            bool modelReady = false;
            std::uint64_t stateRevision = 0;
            double logicalTime = 0.0;
            bool paused = false;
            /** One entry per lane; the count is the target's (`:model :lanes`). */
            std::vector<TimeSliderValueSnapshot> sliders;
        };
    } // namespace bridge
} // namespace worldofcake
