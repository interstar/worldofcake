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
    assert(std::strcmp(speed.mapping, "logarithmic") == 0);
    assert(std::strcmp(speed.unit, "units-per-second") == 0);
    assert(std::strcmp(speed.output, "midi-note") == 0);
    for (double value : {speed.minimum, 20.0, speed.defaultValue, 500.0, speed.maximum}) {
        const double normalized = gbloink::normalize(speed, value);
        const double restored = gbloink::denormalize(speed, normalized);
        assert(std::abs(restored - value) < 1e-9);
    }
}
