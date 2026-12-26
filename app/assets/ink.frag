#include <flutter/runtime_effect.glsl>
precision highp float;
uniform vec2 size;
uniform float time;
uniform float power;
uniform float treble;
uniform float focus;
uniform float thinking;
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
  vec2 p=2.*FlutterFragCoord().xy/size-1.;
  float rim=1.-smoothstep(.79,1.,length(p));
  float breath=.034*sin(time*3.3);
  vec2 u=(p-vec2(0.,.16))/(1.+breath+.24*power-.19*thinking);
  float lift=clamp(-u.y+.21,0.,1.);
  // A folded plume rising from a luminous seed, narrowing into a wisp.
  vec2 drift=vec2(.04*time,time*.61);
  vec2 q=u*2.12+drift;
  vec2 flow=vec2(mist(q),mist(q+vec2(4.7,1.8)))-.5;
  u.x+=lift*(flow.x*.91+.11*sin(6.*u.y+time*2.));
  float radius=length(u);
  float twist=thinking*(time*4.-radius*5.);
  vec2 swirl=vec2(cos(twist)*u.x-sin(twist)*u.y,sin(twist)*u.x+cos(twist)*u.y);
  vec2 warped=swirl*2.4+drift+vec2(flow.y,-flow.x)*(2.3+treble);
  float n=mist(warped);
  float fold=mist(warped*1.48+vec2(2.7*n,-1.9*n)-drift*.7);
  vec2 shape=u+flow*(.33+.34*lift);
  float width=.42+.13*power-.29*lift;
  float plume=length(vec2(shape.x/width,shape.y/(.48+.71*lift)));
  float veil=1.-smoothstep(.32,1.62,plume);
  float silk=1.-smoothstep(.0,.105,abs(n+.4*fold-.68));
  float core=1.-smoothstep(.07,.40+.07*power,length(shape*vec2(1.1,.92)));
  float light=clamp(core*1.35+silk*.36+fold*.24,0.,1.);
  float hue=smoothstep(-.36,.36,swirl.x+flow.x*1.33+.24*(fold-.48));
  vec3 tint=mix(vec3(.39,.19,.92),vec3(1.,.38,.68),hue);
  vec3 color=mix(tint,vec3(1.),mix(light,1.,focus*.62));
  float alpha=rim*clamp(core+veil*(.04+.78*smoothstep(.21,.73,fold)+.54*silk)+.21*exp(-3.8*radius),0.,1.);
  fragColor=vec4(color*alpha,alpha);
}
