#pragma once
#include <math.h>
// Polar contours, in the Material loading-indicator sequence. Sampling the
// same angles for each outline lets adjacent shapes share a continuous edge.
static inline double UTShapeRadius(int shape,double a) {
    double x=fabs(cos(a)),y=fabs(sin(a));
    switch(shape){
        case 0: return .85+.13*cos(12*a);
        case 1: return .924+.073*cos(9*a);
        case 2: return .883+.075*cos(5*a)+.014*cos(10*a);
        case 3: return y>=.774? .55/y : .45*x+sqrt(.55*.55-.45*.45*y*y);
        case 4: return .83+.16*cos(8*a);
        case 5: return .87-.119*cos(4*a);
        default: return 1./sqrt(x*x+2.25*y*y);
    }
}
