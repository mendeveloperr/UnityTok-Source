#pragma once
#include <math.h>
// Only real playback positions count, including a player paused in the final frames.
static inline int UTShowEpisode(double duration,double now) {
    return isfinite(now) && isfinite(duration) && duration>1 && now>0 && now<=duration+.5 &&
        duration-now<=fmin(4.0,duration*.20);
}
