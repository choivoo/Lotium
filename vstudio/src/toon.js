// 카툰 셰이더: MToon 규격의 핵심(기본색/그림자색/경계/외곽선)을 직접 구현
import * as THREE from 'three';
export const LIGHT = { dir: { value: new THREE.Vector3(-.4, .55, .74).normalize() }, tint: { value: new THREE.Color(1, 1, 1) }, rim: { value: new THREE.Color(0, 0, 0) } };
const BLANK = (() => { const t = new THREE.DataTexture(new Uint8Array([255, 255, 255, 255]), 1, 1); t.needsUpdate = true; return t; })();
const VERT = ol => `
#include <common>
#include <morphtarget_pars_vertex>
#include <skinning_pars_vertex>
varying vec2 vUv; varying vec3 vN; varying vec3 vE;
${ol ? 'uniform float olWidth; uniform sampler2D olMap;' : ''}
void main(){ vUv=uv;
#include <beginnormal_vertex>
#include <morphinstance_vertex>
#include <morphnormal_vertex>
#include <skinbase_vertex>
#include <skinnormal_vertex>
#include <begin_vertex>
#include <morphtarget_vertex>
#include <skinning_vertex>
vec4 w=modelMatrix*vec4(transformed,1.); vN=normalize(mat3(modelMatrix)*objectNormal); vE=cameraPosition-w.xyz;
${ol ? 'float d=length(vE); w.xyz+=vN*olWidth*texture2D(olMap,uv).g*clamp(d*.55,.45,1.6);' : ''}
gl_Position=projectionMatrix*viewMatrix*w; }`;
const defs = o => ({ ...(o.alphaMode === 'MASK' ? { MASK: 1 } : {}), ...(o.alphaMode === 'BLEND' ? { BLEND: 1 } : {}) });
export function toonMaterial(o) {
  const m = new THREE.ShaderMaterial({ defines: defs(o), side: o.side, transparent: o.alphaMode === 'BLEND', vertexShader: VERT(false),
    uniforms: { color: { value: o.color }, opacity: { value: o.opacity }, map: { value: o.map || BLANK }, shade: { value: o.shade }, shadeMap: { value: o.shadeMap || BLANK }, shift: { value: o.shift }, toony: { value: o.toony }, cutoff: { value: o.cutoff }, L: LIGHT.dir, tint: LIGHT.tint, rim: LIGHT.rim },
    fragmentShader: `uniform vec3 color,shade,L,tint,rim; uniform float opacity,shift,toony,cutoff; uniform sampler2D map,shadeMap; varying vec2 vUv; varying vec3 vN,vE;
void main(){ vec4 t=texture2D(map,vUv); float a=t.a*opacity;
#ifdef MASK
 if(a<cutoff) discard; a=1.;
#elif !defined(BLEND)
 a=1.;
#endif
 vec3 n=normalize(vN)*(gl_FrontFacing?1.:-1.); float s=dot(n,L)+shift; float e=max(1.-toony,.015); float k=clamp((s+e)/(2.*e),0.,1.);
 vec3 c=mix(shade*texture2D(shadeMap,vUv).rgb,color*t.rgb,k)*tint;
 float f=1.-max(dot(n,normalize(vE)),0.); c+=rim*smoothstep(.62,.7,f)*smoothstep(-.1,.25,dot(n,normalize(vec3(.6,.35,-.7))));
 gl_FragColor=vec4(c,a);
 #include <colorspace_fragment>
}` }); return m;
}
export function outlineMaterial(o) {
  const m = new THREE.ShaderMaterial({ defines: defs(o), side: THREE.BackSide, vertexShader: VERT(true), uniforms: { olWidth: { value: o.olWidth }, olMap: { value: o.olMap || BLANK }, olColor: { value: o.olColor }, map: { value: o.map || BLANK }, cutoff: { value: o.cutoff } },
    fragmentShader: `uniform vec3 olColor; uniform sampler2D map; uniform float cutoff; varying vec2 vUv; void main(){
#if defined(MASK) || defined(BLEND)
 if(texture2D(map,vUv).a<max(cutoff,.3)) discard;
#endif
 gl_FragColor=vec4(olColor,1.);
 #include <colorspace_fragment>
}` }); m.isOutline = true; return m;
}
