#pragma once
#include <math.h>

// All measurements are in points. Reserve the full hit areas even when the
// selected title has to shrink. The camera target follows its actual slot.
typedef struct { double small, active, gap; } UTNothingSlots;
static inline UTNothingSlots UTNothingMeasure(double width, double height, int n, int selected) {
    if(n<1 || width<=0 || height<=0)return (UTNothingSlots){0};
    double gap=fmin(9.,width/(n*7.));
    double freeWidth=width-gap*(n-1);
    double small=fmin(height,freeWidth/(n+(selected?1.20:0)));
    if(n>1 && selected)small=fmax(small,fmin(fmin(height,42.),freeWidth/n));
    return (UTNothingSlots){small,selected?freeWidth-small*(n-1):small,gap};
}
