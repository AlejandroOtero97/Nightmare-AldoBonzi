// Igual que psx_retro, para mallas de una sola capa (follaje, rejas, fachadas).
shader_type spatial;
render_mode specular_disabled, cull_disabled;

#define NEAR_FADE
#include "res://shaders/psx_retro.gdshaderinc"
