// Goldenpond's generated control metadata. Built with -I core/native -I generated/rack/native
// -I apps/goldenpond/native (see docs/BUILD_INSTRUCTIONS.md).
#include "worldofcake/generated/goldenpond/GoldenpondControlMetadataGenerated.h"

#include <cassert>
#include <cmath>
#include <cstring>

int main()
{
    using namespace worldofcake::metadata;

    const auto& velocity = goldenpond::kVelocity0;
    assert(std::strcmp(velocity.unit, "midi-velocity") == 0);
    assert(std::strcmp(velocity.output, "midi-note") == 0);
    // Linear: hosts work in values; its start position follows from the default value.
    assert(!velocity.curved);
    assert(std::abs(velocity.defaultPosition - (velocity.defaultValue - velocity.minimum) / (velocity.maximum - velocity.minimum)) < 1e-6);
    assert(goldenpond::kKeyselect.choiceCount == 12);
    assert(goldenpond::kKeyselect.choices[goldenpond::kKeyselect.defaultIndex].value == 0.0);
}
