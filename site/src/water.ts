// A shallow viewing angle compresses the back half of the water plane.
// The moving bands are reflections from the slope of travelling waves.
const fragment = `#version 300 es
precision highp float;
in vec2 uv;
out vec4 color;
uniform float t;
uniform vec3 drops[3];

vec2 plane(vec2 q) {
  vec2 p = (q-vec2(.5,.527))*vec2(2.,2.85);
  return p/(1.+.35*p.y);
}
float sq(float x){return x*x;}
void main(){
  vec2 p=plane(uv);
  float r=length(p);
  vec2 n=p/max(r,.001);
  float side=abs(n.x);
  float jitter=sin(p.x*19.+p.y*9.+t*.58)*sin(p.y*16.-t*.43);
  float phase=r*30.-t*3.25+.095*jitter;
  float swell=r*15.6-t*1.99;
  float slope=sin(phase)+.32*sin(swell)+.20*sin(r*51.-t*4.25+.25*jitter);
  float impact=0.;
  for(int i=0;i<3;i++){
    float age=t-drops[i].z;
    if(age>=0. && age<3.6){
      float d=length(p-plane(drops[i].xy));
      float x=d-age*.68;
      impact+=sin(39.*x)*exp(-42.*x*x-1.3*age)*smoothstep(0.,.14,age)*2.;
    }
  }
  slope+=impact;
  float noise=fract(52.982*fract(dot(gl_FragCoord.xy,vec2(.06711,.00584))));
  float ripples=sin(74.*p.x+36.*p.y+t*.84)*sin(119.*p.y-t*1.7);
  float fine=.055*sin(130.*r-6.*t+jitter*3.)+.067*(noise-.5)+.026*ripples;
  float incidence=slope+.16*n.y+fine;
  float crest=cos(phase-.63)+.024*ripples;
  float sheen=exp(-sq((crest-1.)*4.))*smoothstep(.28,.91,side);
  float band=exp(-sq((incidence-.83)*3.7));
  float glint=exp(-sq((incidence-.82)*12.));
  float scatter=exp(-sq((incidence-.62)*1.65));
  float lighting=.12+.88*pow(side,3.)*(.72+.28*sin(9.*n.y+2.*n.x+.64*t));
  float envelope=(1.-smoothstep(.92,1.36,r))*smoothstep(.16,.55,r);
  float strength=(.68+.32*cos(swell-.5))*envelope*lighting;
  float light=(.39*scatter+.73*band+.94*glint+.85*sheen)*strength;
  light+=.24*sheen*envelope;
  vec3 ember=vec3(1.65,.335,.038)*light+vec3(.04,.13,.07)*light*light;
  vec3 reflection=vec3(.115,.078,.06)*(.5+.5*cos(phase))*(.8+.3*ripples+.15*noise)*envelope;
  color=vec4(ember+reflection,1.);
}`;

export function water(container: Element, stage: HTMLElement) {
  const canvas = document.createElement("canvas");
  const gl = canvas.getContext("webgl2", {
    alpha: false,
    antialias: false,
    depth: false,
    powerPreference: "low-power",
  });
  if (!gl) return;
  const program = gl.createProgram()!;
  function attach(type: number, source: string) {
    const shader = gl!.createShader(type)!;
    gl!.shaderSource(shader, source);
    gl!.compileShader(shader);
    gl!.attachShader(program, shader);
    gl!.deleteShader(shader);
  }
  attach(
    gl.VERTEX_SHADER,
    `#version 300 es
  out vec2 uv;
  void main(){
    vec2 p=vec2(gl_VertexID==1?2.:0.,gl_VertexID==2?2.:0.);
    uv=vec2(p.x,1.-p.y);
    gl_Position=vec4(p*2.-1.,0.,1.);
  }`,
  );
  attach(gl.FRAGMENT_SHADER, fragment);
  gl.linkProgram(program);
  if (!gl.getProgramParameter(program, gl.LINK_STATUS)) {
    gl.deleteProgram(program);
    return;
  }
  gl.useProgram(program);
  const clock = gl.getUniformLocation(program, "t");
  const taps = gl.getUniformLocation(program, "drops[0]");
  const drops = new Float32Array([0.5, 0.53, 0, 0, 0, -10, 0, 0, -10]);
  let time = 0,
    last = 0,
    id = 0,
    shown = false;
  function draw() {
    gl!.uniform1f(clock, time);
    gl!.uniform3fv(taps, drops);
    gl!.drawArrays(gl!.TRIANGLES, 0, 3);
  }
  function resize() {
    const scale = Math.min(
      devicePixelRatio,
      1.6,
      1600 / container.clientWidth,
      Math.sqrt(950000 / (container.clientWidth * container.clientHeight)),
    );
    canvas.width = Math.max(1, Math.round(container.clientWidth * scale));
    canvas.height = Math.max(1, Math.round(container.clientHeight * scale));
    gl!.viewport(0, 0, canvas.width, canvas.height);
    draw();
  }
  function frame(now: number) {
    id = requestAnimationFrame(frame);
    if (now - last < 31) return;
    time += Math.min(0.066, (now - last) / 1000);
    last = now;
    draw();
  }
  function sync() {
    cancelAnimationFrame(id);
    if (shown && !document.hidden) {
      last = performance.now();
      id = requestAnimationFrame(frame);
    }
  }
  function tap(e: PointerEvent) {
    const box = canvas.getBoundingClientRect();
    drops.copyWithin(3, 0, 6);
    drops.set([
      (e.clientX - box.left) / box.width,
      (e.clientY - box.top) / box.height,
      time,
    ]);
  }
  const visible = new IntersectionObserver(([entry]) => {
    shown = entry.isIntersecting;
    sync();
  });
  const size = new ResizeObserver(resize);
  function dispose() {
    cancelAnimationFrame(id);
    size.disconnect();
    visible.disconnect();
    stage.removeEventListener("pointerdown", tap);
    document.removeEventListener("visibilitychange", sync);
    canvas.remove();
    gl!.deleteProgram(program);
  }
  canvas.addEventListener("webglcontextlost", dispose, { once: true });
  stage.addEventListener("pointerdown", tap);
  document.addEventListener("visibilitychange", sync);
  resize();
  container.append(canvas);
  size.observe(container);
  visible.observe(stage);
  return dispose;
}
