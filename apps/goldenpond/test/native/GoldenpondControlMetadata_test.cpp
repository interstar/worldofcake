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
    assert(std::abs(goldenpond::normalize(velocity, velocity.minimum)) < 1e-12);
    assert(std::abs(goldenpond::normalize(velocity, velocity.maximum) - 1.0) < 1e-12);
    assert(goldenpond::kKeyselect.choiceCount == 12);
    assert(goldenpond::kKeyselect.choices[goldenpond::kKeyselect.defaultIndex].value == 0.0);
}
