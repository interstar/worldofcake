#pragma once

// KDiagram's snapshot types: what its control runner hands the host's UI thread (Rack module, JUCE
// editor). The shared types (points, commands, events) are in core's WorldOfCakeBridgeTypes.h.
#include "WorldOfCakeBridgeTypes.h"

namespace worldofcake
{
    namespace bridge
    {
        struct KDiagramNodeSnapshot
        {
            int type = 0; // circle=0, triangle=1, square=2, terminus=3; matches NodeType.hx
            double x = 0.0;
            double y = 0.0;
        };
        struct KDiagramArcSnapshot
        {
            int source = -1;
            int destination = -1;
        };
        struct KDiagramCursorSnapshot
        {
            double x = 0.0, y = 0.0, targetX = 0.0, targetY = 0.0;
            double speed = 0.0;
            // Where the cursor's speed knob is turned to (0..1), from the knob's curve in Haxe.
            double speedPosition = 0.0;
            int colour = 0, channel = 1;
            bool moving = false;
        };
        struct KDiagramVisualSnapshot
        {
            std::uint64_t generation = 0;
            bool modelReady = false;
            std::uint64_t stateRevision = 0;
            double logicalTime = 0.0;
            bool paused = false;
            bool terminusEnabled = true;
            double radius = 0.9;
            int selectedCursor = 0;
            int scaleIndex = 0;
            double noteLength = 0.05;
            double noteLengthPosition = 0.0;
            std::vector<KDiagramNodeSnapshot> nodes;
            std::vector<KDiagramArcSnapshot> arcs;
            std::array<KDiagramCursorSnapshot, 3> cursors{};
        };
    } // namespace bridge
} // namespace worldofcake
