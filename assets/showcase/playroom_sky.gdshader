shader_type sky;
// Lightweight atmospheric gradient with a sun-relative scattering lobe.
// Delirium uses Bevy's atmosphere LUTs; this is a Compatibility-safe approximation.
uniform vec4 horizon : source_color = vec4(0.79,0.83,0.88,1.0);
uniform vec4 zenith : source_color = vec4(0.37,0.56,0.77,1.0);
void sky(){
 float h=max(EYEDIR.y,0.0);
 vec3 c=mix(horizon.rgb,zenith.rgb,pow(h,0.55));
 if(LIGHT0_ENABLED){
  float toward=max(dot(EYEDIR,LIGHT0_DIRECTION),0.0);
  c=mix(c,vec3(0.94,0.93,0.89),pow(toward,16.0)*0.18);
 }
 COLOR=c;
}
