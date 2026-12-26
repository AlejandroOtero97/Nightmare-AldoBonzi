// Material PSX del colectivo 56: como psx_retro, y el alfa de la textura marca
// la luz interior de las ventanillas.
shader_type spatial;
render_mode specular_disabled, cull_back;

#define WINDOW_GLOW
#include "res://shaders/psx_retro.gdshaderinc"
