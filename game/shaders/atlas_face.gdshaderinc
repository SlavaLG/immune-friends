// Contours use the original 50/25/66-point sampling, with continuous pose weights.
uniform highp sampler2D face_curves : filter_nearest, repeat_disable;
uniform highp sampler2D face_rows : filter_nearest, repeat_disable;
varying flat int face_row;
varying vec2 face_point;
varying flat vec4 gaze_pair;
const vec3 INK=vec3(87.,59.,49.)/255.;
const vec3 CREAM=vec3(255.,242.,214.)/255.;
const vec3 WATER=vec3(184.,233.,240.)/255.;

vec4 record_at(int row,int column){
 return texelFetch(face_rows,ivec2(column,row),0);
}

// Same pupil containment test as the reference rig, once per vertex.
vec2 pupil_center(vec4 aim,float anger,float side){
 float gx=aim.x*0.174*0.48;
 float ey=0.221*sqrt(max(0.,1.-gx*gx/(0.174*0.174)));
 float top=max(-ey,-side*anger*0.32*gx+mix(-0.221*1.2,-0.221*0.42,anger));
 float gy=mix(aim.y*0.221*0.43,(top+ey)*0.5+aim.y*(ey-top)*0.36,smoothstep(0.,1.,anger));
 vec2 gaze=vec2(gx,gy);
 for(int j=0;j<16;j++){
  bool fits=true;
  vec2 norm=gaze/vec2(0.174,0.221);
  for(int k=0;k<24;k++){
   float a=float(k)*TAU/24.;
   vec2 q=norm+vec2(cos(a)*0.47,sin(a)*0.61);
   if(dot(q,q)>0.86*0.86){fits=false;break;}
  }
  if(fits)break;
  gaze*=0.9;
 }
 return gaze*(1.-aim.z);
}

vec2 contour_point(int row,int index,int count,vec4 pair){
 vec2 p=texelFetch(face_curves,ivec2(index,int(pair.x)),0).xy*pair.y;
 if(count>1)p+=texelFetch(face_curves,ivec2(index,int(pair.z)),0).xy*pair.w;
 for(int k=2;k<count;k+=2){
  vec4 extra=record_at(row,5+k/2);
  p+=texelFetch(face_curves,ivec2(index,int(extra.x)),0).xy*extra.y;
  p+=texelFetch(face_curves,ivec2(index,int(extra.z)),0).xy*extra.w;
 }
 return p;
}

float segment2(vec2 p,vec2 a,vec2 b){
 vec2 v=b-a;
 vec2 d=p-a-v*clamp(dot(p-a,v)/max(dot(v,v),1e-14),0.,1.);
 return dot(d,d);
}

// Distance, winding and signed area in local face coordinates.
vec2 contour(vec2 p,int row,int offset,int size,int count,vec4 pair,vec2 lid,bool closed){
 vec2 a=contour_point(row,offset,count,pair);
 a.y=a.y*lid.x+lid.y;
 vec2 first=a;
 float d=100.;
 bool inside=false;
 float area=0.;
 for(int i=1;i<=size;i++){
  if(i==size&&!closed)break;
  vec2 b=first;
  if(i<size){
   b=contour_point(row,offset+i,count,pair);
   b.y=b.y*lid.x+lid.y;
  }
  d=min(d,segment2(p,a,b));
  area+=a.x*b.y-b.x*a.y;
  if((a.y>p.y)!=(b.y>p.y)){
   if(p.x<a.x+(p.y-a.y)*(b.x-a.x)/(b.y-a.y))inside=!inside;
  }
  a=b;
 }
 return vec2((inside&&closed?-1.:1.)*sqrt(d),abs(area)*0.5);
}

void layer(inout vec4 c,vec3 rgb,float a){
 a=clamp(a,0.,1.);
 c=vec4(rgb*a,a)+c*(1.-a);
}

float edge(float d,float radius,float aa){
 return clamp(0.5-(d-radius)/min(2.*radius,aa),0.,1.);
}

float oval(vec2 p,vec2 r){
 vec2 q=p/max(r,vec2(1e-6));
 return (length(q)-1.)/max(length(normalize(q+vec2(1e-8))/max(r,vec2(1e-6))),1.);
}

vec4 shade_face(vec2 p,int row,vec4 gaze,float pixel){
 vec4 meta=record_at(row,0);
 vec4 aim=record_at(row,1);
 vec4 mood=record_at(row,2);
 vec4 fx=record_at(row,3);
 vec2 es=record_at(row,4).xy;
 vec4 pair=record_at(row,5);
 int count=int(meta.w);
 float radius=max(0.275/meta.x,0.01);
 // Cap the smoothing footprint in screen pixels when zoomed in.
 float aa=1.25*min(pixel,1.0/meta.x);
 radius+=0.18*max(0.,1.0/meta.x-pixel);
 float stroke=radius+aa;
 float border=pixel*0.5;
 float eps=0.01/(meta.x*meta.x);
 vec4 result=vec4(0.);
 for(int i=0;i<2;i++){
  float side=float(i)*2.-1.;
  vec2 q=p-vec2(side*0.215,i==1?-0.025:0.);
  if(abs(q.x)>0.21+stroke+border)continue;
  if(mood.y<0.999&&abs(q.y)<0.23+stroke+border){
   vec2 eye=contour(q,row,i*50,50,count,pair,vec2(1.-meta.z,meta.z*0.025*es.y),true);
   float alpha=meta.y*(1.-mood.y);
   if(eye.y>eps){
    layer(result,CREAM,alpha*edge(eye.x,border,aa));
    vec2 center=(i==0?gaze.xy:gaze.zw)*es;
    float pupil=oval(q-center,vec2(0.174*0.47,0.221*0.61)*es*mix(1.,aim.w,aim.z));
    layer(result,INK,alpha*edge(max(pupil,eye.x),border,aa));
   }
   layer(result,INK,alpha*edge(abs(eye.x),radius,aa));
  }
  if(mood.y>0.001&&abs(q.y)<0.21+stroke){
   vec2 prev=vec2(0.);
   float d=10.;
   for(int j=1;j<=72;j++){
    float u=float(j)/72.;
    float a=u*TAU*1.8+fx.x*0.8;
    vec2 b=vec2(cos(a),sin(a))*u*0.174*1.14;
    d=min(d,segment2(q,prev,b));prev=b;
   }
   layer(result,INK,meta.y*mood.y*edge(sqrt(d),radius,aa));
  }
  if(fx.y>0.001&&q.y<stroke){
   float brow=contour(q,row,100+i*25,25,count,pair,vec2(1.,0.),false).x;
   layer(result,INK,meta.y*fx.y*edge(brow,radius,aa));
  }
  if(mood.z>0.001){
   vec2 a=vec2(0.104,0.009);
   vec2 b=vec2(0.104-0.12*mood.z,0.115);
   vec2 c=vec2(0.104-0.235*mood.z,0.11);
   vec2 prev=a*es;
   float d=10.;
   for(int j=1;j<=16;j++){
    float t=float(j)/16.;
    vec2 next=mix(mix(a,b,t),mix(b,c,t),t)*es;
    d=min(d,segment2(q*vec2(-side,1.),prev,next));prev=next;
   }
   layer(result,INK,meta.y*mood.z*edge(sqrt(d),radius,aa));
  }
  if(mood.w>0.001){
   vec2 tear=vec2(side*0.115,0.30+fract(fx.x*0.8+(side+1.)*0.21)*0.27)*es;
   float pool=oval(q-vec2(0.,0.193)*es,vec2(0.15,0.046*mood.w)*es);
   float drop=oval(q-tear,vec2(0.035,0.07)*mood.w);
   layer(result,WATER,meta.y*edge(min(pool,drop),border,aa));
  }
 }
 if(fx.z>0.001){
  float blush=oval(vec2(abs(p.x),p.y)-vec2(0.35,0.25),vec2(0.11,0.045));
  layer(result,vec3(0.84,0.37,0.47),fx.z*0.45*step(blush,0.));
 }
 if(fx.w<0.5&&p.y>0.23-stroke-border&&abs(p.x)<0.23+stroke+border){
  vec2 mouth=contour(p,row,150,66,count,pair,vec2(1.,0.),true);
  if(mouth.y>eps)layer(result,INK,meta.y*edge(mouth.x,border,aa));
  layer(result,INK,meta.y*edge(abs(mouth.x),radius,aa));
 }
 return vec4(result.rgb/max(result.a,1e-6),result.a);
}
