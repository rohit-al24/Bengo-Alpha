#include <flutter/runtime_effect.glsl>
precision highp float;
uniform vec2 size;
uniform float time;
uniform float power;
uniform float treble;
uniform float focus;
out vec4 fragColor;

float hash21(vec2 p) {
  vec3 a = fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
  a += dot(a,a.yzx+33.33);
  return fract((a.x+a.y)*a.z);
}
float noise2(vec2 p) {
  vec2 i=floor(p),f=fract(p);
  f=f*f*(3.-2.*f);
  return mix(mix(hash21(i),hash21(i+vec2(1.,0.)),f.x),
    mix(hash21(i+vec2(0.,1.)),hash21(i+1.),f.x),f.y);
}
float mist(vec2 p){
  float n=0.;
  float weight=.54;
  for(int i=0;i<4;i++){
    n+=weight*noise2(p);
    p=mat2(1.63,1.21,-1.21,1.63)*p+vec2(5.2,8.1);
    weight*=.48;
  }
  return n;
}
void main(){
  vec2 uv=FlutterFragCoord().xy/size;
  vec2 p=(uv-.5)*2.;
  p/=1.+.25*power;
  vec2 q=p*1.75;
  // Advect two layers at different speeds, folding the wisps back into the plume.
  vec2 drift=vec2(.15*sin(time*.7),time*.24);
  vec2 flow=vec2(mist(q+drift),mist(q+drift*1.25+vec2(8.2,3.7)))-.5;
  vec2 curl=vec2(flow.y,-flow.x);
  vec2 warp=q+curl*(2.6+.45*treble)+drift;
  float n=mist(warp);
  float fold=mist(warp*1.42+vec2(n*3.,n*1.7)-.6*drift);
  float radial=length(p+flow*.36);
  float mask=(1.-smoothstep(.44,1.,radial))*(1.-smoothstep(.75,1.,length((uv-.5)*2.)));
  float ridge=1.-smoothstep(.0,.14,abs(n+.3*fold-.62));
  float body=smoothstep(.19,.72,.55*n+.45*fold);
  float density=mask*(.14+.96*body+.33*ridge);
  vec3 violet=vec3(.50,.31,.93);
  vec3 rose=vec3(1.,.51,.73);
  vec3 tint=mix(violet,rose,smoothstep(-.5,.55,p.x+flow.x*1.7+.24*sin(time)));
  float white=smoothstep(.0,.86,1.-radial*1.45+1.4*(fold-.48)+ridge*.34);
  vec3 color=mix(tint,vec3(1.),mix(white,1.,focus));
  float alpha=clamp(density+.44*white*mask,0.,1.);
  fragColor=vec4(color*alpha,alpha);
}
