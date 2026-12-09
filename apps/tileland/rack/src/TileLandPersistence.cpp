#include "TileLand.hpp"
#include <WocRackStateJson.hpp>
#include <worldofcake/generated/tileland/TilelandControlMetadataGenerated.h>

namespace
{
    float clampUnit(float value)
    {
        if (value < 0.f)
            return 0.f;
        if (value > 1.f)
            return 1.f;
        return value;
    }
} // namespace

json_t* TileLand::dataToJson()
{
    return worldofcake::rack::makeStateJson(runner->exportStateJson());
}

void TileLand::dataFromJson(json_t* root)
{
    auto state = worldofcake::rack::readStateJson(root);
    if (state.empty()) {
        return;
    }
    runner->importStateJson(state);
    const auto snapshot = runner->latestVisualSnapshot();
    // The model publishes where each speed knob should be turned to (see KnobScale in Haxe).
    for (int i = 0; i < 3; ++i) {
        const float position = static_cast<float>(snapshot.cursors[i].speedPosition);
        params[SPEED_CURSOR1_PARAM + i].setValue(position);
        lastSpeedPosition[i] = position;
    }
    params[PAUSE_PARAM].setValue(snapshot.paused ? 1.f : 0.f);
    lastPause = snapshot.paused ? 1 : 0;
    lastReset = 0.f;
}
