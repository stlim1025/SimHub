// 다시보기 3D 효과: 포장 밖(자갈·잔디)을 달리는 바퀴 뒤로 피어오르는 흙먼지.
// 입자는 미리 잡아 둔 칸을 돌려 쓰고(할당 없음), 점 하나를 화면을 보는 둥근 얼룩으로 그린다.
import * as THREE from '../vendor/three/three.module.js';

/** 먼지 종류(앱이 프레임 상태에 싣는 값과 같다). */
export const Dust = Object.freeze({ none: 0, gravel: 1, grass: 2 });

const MAX_PARTICLES = 480;
/** 입자 하나가 사라질 때까지(초)와 그동안 커지는 지름(m). */
const LIFE_S = 1.5;
const START_SIZE_M = 1.1;
const END_SIZE_M = 4.2;
const PEAK_ALPHA = 0.5;
/** 수명의 1/이 값 만에 다 짙어진다(빠른 차 바로 뒤에서 먼지가 보이게 짧게). */
const FADE_IN_RATE = 40;
/** 위로 떠오르는 속도와 옆으로 퍼지는 속도(m/s). */
const RISE_MPS = 1.8;
const SPREAD_MPS = 1.1;
/** 바퀴 하나가 이 거리(m)를 달릴 때마다 입자 하나를 낸다(빨라도 먼지 줄이 끊기지 않게 거리 기준). 초당 상한과, 이 속도 밑이면 내지 않는다. */
const SPACING_M = 0.9;
const MAX_RATE_PER_S = 70;
const MIN_SPEED_MPS = 6;
/** 한 프레임에 여러 개를 낼 때 지난 프레임 자리와 지금 자리 사이에 고르게 놓는다. 그 사이가 이보다 멀면(m) 건너뛴 것으로 보고 지금 자리에만 낸다. */
const TRAIL_GAP_M = 30;
/** 입자를 내는 자리를 흩뜨리는 폭(m). */
const JITTER_M = 0.35;
/** 자갈은 밝은 베이지, 잔디는 풀빛이 도는 흙색(sRGB). */
const COLORS = { [Dust.gravel]: [0.84, 0.78, 0.66], [Dust.grass]: [0.6, 0.55, 0.4] };

const VERTEX = `
attribute float aSize;
attribute float aAlpha;
attribute vec3 aColor;
uniform float uScale;
varying float vAlpha;
varying vec3 vColor;
void main() {
  vAlpha = aAlpha;
  vColor = aColor;
  vec4 mv = modelViewMatrix * vec4(position, 1.0);
  gl_PointSize = aSize * uScale / max(0.1, -mv.z);
  gl_Position = projectionMatrix * mv;
}`;

const FRAGMENT = `
varying float vAlpha;
varying vec3 vColor;
void main() {
  float d = length(gl_PointCoord - 0.5) * 2.0;
  float a = (1.0 - smoothstep(0.15, 1.0, d)) * vAlpha;
  if (a < 0.01) discard;
  gl_FragColor = vec4(vColor, a);
  // 장면의 다른 재질과 같은 톤 매핑·출력 색 공간(빼면 작업 색 공간 값이 그대로 나가 먼지가 어둡게 보인다).
  #include <tonemapping_fragment>
  #include <colorspace_fragment>
}`;

/** [scene]에 먼지 입자 층을 만든다. */
export function buildDust(scene) {
  const position = new Float32Array(MAX_PARTICLES * 3);
  const color = new Float32Array(MAX_PARTICLES * 3);
  const size = new Float32Array(MAX_PARTICLES);
  const alpha = new Float32Array(MAX_PARTICLES);
  const velocity = new Float32Array(MAX_PARTICLES * 3);
  const age = new Float32Array(MAX_PARTICLES).fill(LIFE_S);
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.BufferAttribute(position, 3));
  geometry.setAttribute('aColor', new THREE.BufferAttribute(color, 3));
  geometry.setAttribute('aSize', new THREE.BufferAttribute(size, 1));
  geometry.setAttribute('aAlpha', new THREE.BufferAttribute(alpha, 1));
  const material = new THREE.ShaderMaterial({
    vertexShader: VERTEX,
    fragmentShader: FRAGMENT,
    uniforms: { uScale: { value: 1 } },
    transparent: true,
    depthWrite: false,
  });
  const points = new THREE.Points(geometry, material);
  // 입자가 화면 밖 원점 기준 상자로 잘려 사라지지 않게 한다(위치가 매 프레임 바뀐다).
  points.frustumCulled = false;
  points.renderOrder = 2;
  scene.add(points);

  let next = 0;
  /** 내보내는 양(0 = 끔, 1 = 가득). 품질 단계가 정한다. */
  let rate = 1;
  /** 바퀴마다 다음 입자까지 모자란 양(소수 입자)과 지난 프레임에 먼지를 내던 자리(이번 프레임에 내지 않은 바퀴는 지운다). */
  const carry = new Map();
  const last = new Map();
  const emitting = new Set();
  const linear = new THREE.Color();
  const jitter = () => (Math.random() - 0.5) * 2 * JITTER_M;

  function spawn(x, y, z, kind) {
    const k = next;
    next = (next + 1) % MAX_PARTICLES;
    const rgb = COLORS[kind];
    linear.setRGB(rgb[0], rgb[1], rgb[2], THREE.SRGBColorSpace);
    position.set([x + jitter(), y, z + jitter()], k * 3);
    color.set([linear.r, linear.g, linear.b], k * 3);
    const angle = Math.random() * Math.PI * 2;
    const spread = Math.random() * SPREAD_MPS;
    velocity.set([Math.cos(angle) * spread, RISE_MPS * (0.6 + Math.random() * 0.8), Math.sin(angle) * spread], k * 3);
    age[k] = 0;
  }

  return {
    setRate(value) {
      rate = value;
    },
    /**
     * 바퀴 [key]가 [kind] 위를 [speedMps]로 [dt]초 달렸다: 달린 거리에 비례한 수만큼 지난 자리부터 지금 자리([x], [y], [z])까지 입자를 낸다.
     */
    emit(key, x, y, z, kind, speedMps, dt) {
      if (rate <= 0 || kind === Dust.none || speedMps < MIN_SPEED_MPS || dt <= 0) return;
      const perSecond = Math.min(MAX_RATE_PER_S, speedMps / SPACING_M);
      const wanted = (carry.get(key) || 0) + perSecond * rate * dt;
      const count = Math.floor(wanted);
      carry.set(key, wanted - count);
      const from = last.get(key);
      const joined = from && Math.hypot(x - from[0], z - from[2]) <= TRAIL_GAP_M;
      for (let n = 1; n <= count; n++) {
        const f = joined ? n / count : 1;
        if (joined) spawn(from[0] + (x - from[0]) * f, from[1] + (y - from[1]) * f, from[2] + (z - from[2]) * f, kind);
        else spawn(x, y, z, kind);
      }
      if (count > 0 || !from) last.set(key, [x, y, z]);
      emitting.add(key);
    },
    /** [dt]초만큼 흘려보낸다. [viewHeightPx]·[fovRadians]는 입자 지름(m)을 화면 px로 바꾸는 데 쓴다. */
    update(dt, viewHeightPx, fovRadians) {
      material.uniforms.uScale.value = viewHeightPx / (2 * Math.tan(fovRadians / 2));
      for (const key of last.keys()) {
        if (!emitting.has(key)) last.delete(key);
      }
      emitting.clear();
      let alive = 0;
      for (let k = 0; k < MAX_PARTICLES; k++) {
        if (age[k] >= LIFE_S) {
          alpha[k] = 0;
          continue;
        }
        age[k] += dt;
        const t = Math.min(1, age[k] / LIFE_S);
        position[k * 3] += velocity[k * 3] * dt;
        position[k * 3 + 1] += velocity[k * 3 + 1] * dt;
        position[k * 3 + 2] += velocity[k * 3 + 2] * dt;
        size[k] = START_SIZE_M + (END_SIZE_M - START_SIZE_M) * Math.sqrt(t);
        // 금방 짙어졌다가 천천히 옅어진다.
        alpha[k] = PEAK_ALPHA * Math.min(1, t * FADE_IN_RATE) * (1 - t) * (1 - t);
        alive += 1;
      }
      points.visible = alive > 0;
      geometry.attributes.position.needsUpdate = true;
      geometry.attributes.aColor.needsUpdate = true;
      geometry.attributes.aSize.needsUpdate = true;
      geometry.attributes.aAlpha.needsUpdate = true;
    },
    /** 떠 있는 입자를 모두 지운다(재생 위치를 건너뛰었을 때). */
    clear() {
      age.fill(LIFE_S);
      carry.clear();
      last.clear();
      emitting.clear();
    },
    dispose() {
      scene.remove(points);
      geometry.dispose();
      material.dispose();
    },
  };
}
