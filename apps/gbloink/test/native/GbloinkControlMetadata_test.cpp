// Gbloink's generated control metadata. Built with -I core/native -I generated/rack/native
// -I apps/gbloink/native (see docs/BUILD_INSTRUCTIONS.md).
#include "worldofcake/generated/gbloink/GbloinkControlMetadataGenerated.h"

#include <cassert>
#include <cmath>
#include <cstring>

int main()
{
    using namespace worldofcake::metadata;

    const auto& speed = gbloink::kRedspeed;
    // Logarithmic, so curved: hosts send positions and Haxe applies the curve.
    assert(speed.curved);
    assert(std::strcmp(speed.unit, "units-per-second") == 0);
    assert(std::strcmp(speed.output, "midi-note") == 0);
    // Where the knob starts: log(default / min) / log(max / min), to the 6 places generated.
    const double expected = std::log(speed.defaultValue / speed.minimum) / std::log(speed.maximum / speed.minimum);
    assert(std::abs(speed.defaultPosition - expected) < 1e-6);
    assert(!gbloink::kRedvelocity.curved);
}
