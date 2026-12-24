#pragma once
#include <math.h>
// Translate only the native fast-forward request. Pause, reset and slow
// playback must travel unchanged through every layer of the player.
static inline double UTResolveRate(double nativeRate,double target){
    return fabs(nativeRate-2.)<.001 && target>2. && target<=5. ? target:nativeRate;
}
