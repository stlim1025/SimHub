// 다시보기 3D 화면(three.js). 무엇을 그릴지는 앱(Dart)이 정하고, 이 모듈은 받은 트랙 메시와 매 프레임 상태를 그리기만 한다.
// 프레임 상태(Float32Array): [눈 XYZ, 목표 XYZ, 세로 화각(rad), 차 수, 차마다 (X, Y, Z, 진행 방향, 기울기, R, G, B, 불투명도,
// 스티어 −1~1, 달린 거리(m), 타이어 띠 R, G, B(모르면 R = −1), 옆 기울기(rad, 차 +Z 쪽이 높으면 +),
// DRS 열림(0/1), 브레이크 0~1, 속도(m/s), 먼지(차 +Z 쪽 바퀴 종류 + 3 × −Z 쪽 바퀴 종류, 종류는 effects.js의 Dust))].
import * as THREE from '../vendor/three/three.module.js';
import { REAR_WHEEL, buildCarAssets, buildEnvironment, makeCar } from './car.js';
import { buildDust } from './effects.js';
import { HORIZON_COLOR, Surface, buildGroundMaterial, buildSky, buildTrackMaterials } from './track.js';

const CAMERA_FIELDS = 7;
const HEADER_FIELDS = CAMERA_FIELDS + 1;
const CAR_STRIDE = 19;
/** 먼지 칸에서 한쪽 바퀴 종류가 차지하는 자리 수(3진수 한 자리). */
const DUST_BASE = 3;
/** 먼지가 피어오르기 시작하는 높이(노면 위, m). 둥근 얼룩의 아래 절반이 땅에 묻히지 않을 만큼 띄운다. */
const DUST_LIFT_M = 0.5;
/** 그리기 사이가 이보다 길면(초) 재생이 멈췄거나 건너뛴 것으로 보고 효과 시계를 멈춘다. */
const EFFECT_GAP_S = 0.25;

const NEAR_M = 0.3;
const FAR_M = 2500;
const FOG_START_M = 150;
const FOG_END_M = 1100;
const GROUND_SIZE_M = 8000;
const GROUND_BELOW_M = 0.3;
const MAX_PIXEL_RATIO = 2;
/** 휴대폰으로 보는 화면 짧은 변(CSS px) 기준. */
const PHONE_SCREEN_MAX_PX = 768;
/** 기기 픽셀 비율이 이 이상이면 화소가 촘촘해 안티앨리어싱을 끈다(채우기 비용이 가장 크다). */
const NO_AA_PIXEL_RATIO = 2;
const EXPOSURE = 1.05;

/** 해 방향(위쪽 앞에서 비스듬히). */
const SUN_DIRECTION = new THREE.Vector3(0.35, 0.85, 0.4).normalize();
const SUN_DISTANCE_M = 150;
/** 그림자를 드리우는 범위: 카메라가 보는 곳 둘레 반경(m)과 그림자 지도 해상도. */
const SHADOW_RADIUS_M = 45;
const SHADOW_MAP_SIZE = 2048;
const PHONE_SHADOW_MAP_SIZE = 1024;
const SHADOW_BIAS = -0.0004;
const SHADOW_NORMAL_BIAS = 0.03;

/**
 * 재생 중 프레임이 밀리면 한 단계씩 낮추는 품질(되돌리지 않는다): 픽셀 비율 상한, 그림자, 먼지 양(0 = 끔).
 * 앱이 재생 중에는 매 화면 갱신마다 그리라고 부르므로, 부른 간격이 곧 프레임 간격이다.
 */
const QUALITY_LEVELS = [
  { pixelRatio: MAX_PIXEL_RATIO, shadows: true, dust: 1 },
  { pixelRatio: 1.5, shadows: true, dust: 1 },
  { pixelRatio: 1, shadows: true, dust: 0.5 },
  { pixelRatio: 1, shadows: false, dust: 0 },
];
/** 휴대폰은 처음부터 먼지를 절반만 낸다. */
const PHONE_DUST_RATE = 0.5;
/** 이만큼 프레임을 모아 평균 간격을 본다. */
const QUALITY_WINDOW_FRAMES = 90;
/** 평균 간격이 이보다 길면(약 40fps 밑) 한 단계 낮춘다. */
const QUALITY_SLOW_FRAME_MS = 25;
/** 간격이 이보다 길면 재생이 멈췄던 것으로 보고 모으기를 새로 시작한다. */
const QUALITY_GAP_MS = 120;

/** sRGB(0~1) 꼭짓점 색 배열을 three.js 작업 색 공간(선형)으로 바꾼다. */
function toLinear(colors) {
  const out = new Float32Array(colors.length);
  const c = new THREE.Color();
  for (let i = 0; i < colors.length; i += 3) {
    c.setRGB(colors[i], colors[i + 1], colors[i + 2], THREE.SRGBColorSpace);
    out[i] = c.r;
    out[i + 1] = c.g;
    out[i + 2] = c.b;
  }
  return out;
}

/**
 * [container] 안에 캔버스를 만들고 장면 핸들을 돌려준다. WebGL을 못 쓰면 ok = false(앱이 예전 그림으로 돌아간다).
 */
export function createReplayScene(container) {
  const deviceRatio = window.devicePixelRatio || 1;
  const phone = Math.min(window.screen.width, window.screen.height) < PHONE_SCREEN_MAX_PX;
  const shadowMapSize = phone ? PHONE_SHADOW_MAP_SIZE : SHADOW_MAP_SIZE;
  let renderer;
  try {
    renderer = new THREE.WebGLRenderer({ antialias: deviceRatio < NO_AA_PIXEL_RATIO });
  } catch (e) {
    console.warn('replay3d: WebGL unavailable', e);
    return { ok: false, setTrack() {}, render() {}, lastFrameMs() { return 0; }, dispose() {} };
  }
  renderer.setPixelRatio(Math.min(deviceRatio, MAX_PIXEL_RATIO));
  renderer.outputColorSpace = THREE.SRGBColorSpace;
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = EXPOSURE;
  renderer.shadowMap.enabled = true;
  // 휴대폰은 부드러운 그림자(여러 번 표본) 대신 기본 거르기.
  renderer.shadowMap.type = phone ? THREE.PCFShadowMap : THREE.PCFSoftShadowMap;
  const canvas = renderer.domElement;
  canvas.style.width = '100%';
  canvas.style.height = '100%';
  canvas.style.display = 'block';
  container.style.pointerEvents = 'none';
  container.appendChild(canvas);

  const scene = new THREE.Scene();
  scene.background = new THREE.Color(HORIZON_COLOR);
  scene.fog = new THREE.Fog(HORIZON_COLOR, FOG_START_M, FOG_END_M);
  const sky = buildSky();
  scene.add(sky);
  scene.add(new THREE.HemisphereLight(0xdfe9f5, 0x4a5a40, 1.3));
  const sun = new THREE.DirectionalLight(0xfff4e5, 2.8);
  sun.castShadow = true;
  sun.shadow.mapSize.set(shadowMapSize, shadowMapSize);
  sun.shadow.bias = SHADOW_BIAS;
  sun.shadow.normalBias = SHADOW_NORMAL_BIAS;
  Object.assign(sun.shadow.camera, {
    left: -SHADOW_RADIUS_M,
    right: SHADOW_RADIUS_M,
    top: SHADOW_RADIUS_M,
    bottom: -SHADOW_RADIUS_M,
    near: 1,
    far: SUN_DISTANCE_M * 2,
  });
  sun.shadow.camera.updateProjectionMatrix();
  scene.add(sun, sun.target);
  // 물리 기반 재질(차 칠·트랙)에 비치는 하늘.
  scene.environment = buildEnvironment(renderer, SUN_DIRECTION);
  const carAssets = buildCarAssets();
  const dust = buildDust(scene);
  dust.setRate(phone ? PHONE_DUST_RATE : QUALITY_LEVELS[0].dust);
  const wheelSpot = new THREE.Vector3();
  const viewSize = new THREE.Vector2();
  let lastDraw = 0;

  // 그림자 지도 한 칸 단위로 해를 옮겨, 카메라가 움직여도 그림자 가장자리가 떨리지 않게 한다.
  const lightRight = new THREE.Vector3().crossVectors(new THREE.Vector3(0, 1, 0), SUN_DIRECTION).normalize();
  const lightUp = new THREE.Vector3().crossVectors(SUN_DIRECTION, lightRight).normalize();
  const shadowTexel = (SHADOW_RADIUS_M * 2) / shadowMapSize;
  const aim = new THREE.Vector3();
  const snapped = new THREE.Vector3();
  function placeSun(x, y, z) {
    aim.set(x, y, z);
    const a = Math.round(aim.dot(lightRight) / shadowTexel) * shadowTexel;
    const b = Math.round(aim.dot(lightUp) / shadowTexel) * shadowTexel;
    const c = aim.dot(SUN_DIRECTION);
    snapped.copy(lightRight).multiplyScalar(a).addScaledVector(lightUp, b).addScaledVector(SUN_DIRECTION, c);
    sun.target.position.copy(snapped);
    sun.position.copy(snapped).addScaledVector(SUN_DIRECTION, SUN_DISTANCE_M);
  }

  const camera = new THREE.PerspectiveCamera(55, 1, NEAR_M, FAR_M);
  let trackMeshes = [];
  let trackMaterials = null;
  let ground = null;
  let groundMaterial = null;
  const cars = [];
  let lost = false;
  let lastState = null;
  let frameMs = 0;
  let quality = 0;
  let lastCall = 0;
  let windowMs = 0;
  let windowFrames = 0;

  /** 그리라고 부른 간격으로 프레임 속도를 재고, 느리면 품질을 한 단계 낮춘다. */
  function watchFrameRate() {
    const now = performance.now();
    const gap = now - lastCall;
    lastCall = now;
    if (gap > QUALITY_GAP_MS) {
      windowMs = 0;
      windowFrames = 0;
      return;
    }
    windowMs += gap;
    windowFrames += 1;
    if (windowFrames < QUALITY_WINDOW_FRAMES) return;
    const average = windowMs / windowFrames;
    windowMs = 0;
    windowFrames = 0;
    if (average <= QUALITY_SLOW_FRAME_MS || quality >= QUALITY_LEVELS.length - 1) return;
    quality += 1;
    const level = QUALITY_LEVELS[quality];
    renderer.setPixelRatio(Math.min(deviceRatio, level.pixelRatio));
    renderer.shadowMap.enabled = level.shadows;
    sun.castShadow = level.shadows;
    dust.setRate(phone ? Math.min(PHONE_DUST_RATE, level.dust) : level.dust);
    console.info(`replay3d: quality ${quality} (average frame ${average.toFixed(1)} ms)`);
  }

  canvas.addEventListener('webglcontextlost', (e) => {
    e.preventDefault();
    lost = true;
  });

  function resize() {
    const w = Math.max(1, container.clientWidth);
    const h = Math.max(1, container.clientHeight);
    const size = renderer.getSize(new THREE.Vector2());
    if (size.x !== w || size.y !== h) {
      renderer.setSize(w, h, false);
      camera.aspect = w / h;
      camera.updateProjectionMatrix();
    }
  }
  const observer = new ResizeObserver(() => {
    resize();
    if (lastState) draw(lastState);
  });
  observer.observe(container);

  // 화면 밖(스크롤로 벗어남)이거나 탭이 숨으면 그리지 않는다. 다시 보이면 마지막 상태를 한 번 그린다.
  let onScreen = true;
  const visible = () => onScreen && !document.hidden;
  const showAgain = () => {
    if (visible() && lastState) draw(lastState);
  };
  const viewport = new IntersectionObserver((entries) => {
    onScreen = entries[entries.length - 1].isIntersecting;
    showAgain();
  });
  viewport.observe(container);
  document.addEventListener('visibilitychange', showAgain);

  function clearTrack() {
    for (const mesh of trackMeshes) {
      scene.remove(mesh);
      mesh.geometry.dispose();
    }
    trackMeshes = [];
    if (trackMaterials) {
      for (const m of Object.values(trackMaterials)) {
        m.map?.dispose();
        // 넓은 얼룩·고무 지도 무늬(여러 재질이 함께 쓰는 것은 두 번 지워도 된다).
        for (const t of m.userData.textures || []) t.dispose();
        m.dispose();
      }
      trackMaterials = null;
    }
    if (ground) {
      scene.remove(ground);
      ground.geometry.dispose();
      groundMaterial.dispose();
      ground = null;
    }
  }

  /**
   * 면 종류별 층(같은 순서의 배열: 종류 번호, 위치, 무늬 좌표, 꼭짓점 색), 넓은 바닥 색, 가장 낮은 노면 높이, 시가지인지,
   * 고무 지도([rubber] = 한 칸 1바이트 격자 [rubberWidth] × [rubberHeight], 가로 = 트랙 길이 [rubberLengthM],
   * 세로 = 중심선 좌우 ±[rubberHalfWidthM]. 없으면 빈 배열).
   */
  function setTrack(
    surfaces,
    positions,
    uvs,
    colors,
    groundRgb,
    minElevation,
    street,
    rubber,
    rubberWidth,
    rubberHeight,
    rubberLengthM,
    rubberHalfWidthM,
  ) {
    clearTrack();
    dust.clear();
    trackMaterials = buildTrackMaterials(
      renderer,
      street,
      rubber && rubber.length > 0
        ? { data: rubber, width: rubberWidth, height: rubberHeight, lengthM: rubberLengthM, halfWidthM: rubberHalfWidthM }
        : null,
    );
    for (let k = 0; k < surfaces.length; k++) {
      const surface = surfaces[k];
      const geometry = new THREE.BufferGeometry();
      geometry.setAttribute('position', new THREE.BufferAttribute(new Float32Array(positions[k]), 3));
      geometry.setAttribute('uv', new THREE.BufferAttribute(new Float32Array(uvs[k]), 2));
      geometry.setAttribute('color', new THREE.BufferAttribute(toLinear(colors[k]), 3));
      geometry.computeVertexNormals();
      const mesh = new THREE.Mesh(geometry, trackMaterials[surface]);
      mesh.receiveShadow = surface !== Surface.fence;
      // 펜스(반투명)는 불투명한 면 다음에 그린다.
      if (surface === Surface.fence) mesh.renderOrder = 1;
      scene.add(mesh);
      trackMeshes.push(mesh);
    }

    groundMaterial = buildGroundMaterial(renderer, street, GROUND_SIZE_M);
    groundMaterial.material.color.setRGB(groundRgb[0], groundRgb[1], groundRgb[2], THREE.SRGBColorSpace);
    ground = new THREE.Mesh(new THREE.PlaneGeometry(GROUND_SIZE_M, GROUND_SIZE_M).rotateX(-Math.PI / 2), groundMaterial.material);
    ground.position.y = minElevation - GROUND_BELOW_M;
    ground.receiveShadow = true;
    scene.add(ground);
  }

  function draw(state) {
    if (lost || !visible()) return;
    resize();
    const start = performance.now();
    camera.position.set(state[0], state[1], state[2]);
    camera.fov = (state[6] * 180) / Math.PI;
    camera.updateProjectionMatrix();
    camera.lookAt(state[3], state[4], state[5]);
    sky.position.copy(camera.position);
    placeSun(state[3], state[4], state[5]);
    if (ground) {
      ground.position.set(state[3], ground.position.y, state[5]);
      groundMaterial.follow(state[3], state[5]);
    }

    // 효과(DRS 날개·브레이크 열·먼지)가 흐르는 시간: 그리기 사이 간격. 멈췄다 다시 그리거나 건너뛰면 0으로 본다.
    const gap = (start - lastDraw) / 1000;
    lastDraw = start;
    const dt = gap > 0 && gap <= EFFECT_GAP_S ? gap : 0;
    if (gap > EFFECT_GAP_S) dust.clear();

    const count = state[CAMERA_FIELDS];
    while (cars.length < count) {
      const car = makeCar(carAssets);
      scene.add(car.group);
      cars.push(car);
    }
    for (let k = 0; k < cars.length; k++) {
      const car = cars[k];
      car.group.visible = k < count;
      if (k >= count) continue;
      const o = HEADER_FIELDS + k * CAR_STRIDE;
      car.group.position.set(state[o], state[o + 1], state[o + 2]);
      // 앞이 +X인 차: 진행 방향(X → Z)만큼 Y축으로, 오르막만큼 차 옆축(Z)으로, 뱅크만큼 차 앞축(X)으로 돌린다
      // (YZX 순서: 옆으로 기울인 뒤 앞뒤로 숙이고 방향을 돌린다. +X 축 둘레 양의 회전은 +Z 쪽을 내리므로 부호를 뒤집는다).
      car.group.rotation.set(-state[o + 14], -state[o + 3], state[o + 4]);
      car.setColor(state[o + 5], state[o + 6], state[o + 7]);
      car.setOpacity(state[o + 8]);
      car.setWheels(state[o + 9], state[o + 10]);
      car.setTyre(state[o + 11], state[o + 12], state[o + 13]);
      const speedMps = state[o + 17];
      car.setEffects(state[o + 15] > 0.5, state[o + 16], speedMps, dt);
      // 포장 밖을 달리는 쪽 뒷바퀴에서 먼지를 낸다(반투명 고스트는 내지 않는다).
      const dustCode = state[o + 8] < 1 ? 0 : Math.round(state[o + 18]);
      if (dustCode > 0 && dt > 0) {
        car.group.updateMatrixWorld();
        for (const [side, kind] of [[1, dustCode % DUST_BASE], [-1, Math.floor(dustCode / DUST_BASE)]]) {
          if (kind === 0) continue;
          wheelSpot.set(REAR_WHEEL.x, DUST_LIFT_M, side * REAR_WHEEL.z).applyMatrix4(car.group.matrixWorld);
          dust.emit(k * 2 + (side > 0 ? 0 : 1), wheelSpot.x, wheelSpot.y, wheelSpot.z, kind, speedMps, dt);
        }
      }
    }
    // 점 크기는 그리기 버퍼 화소 단위다(기기 픽셀 비율이 곱해진 높이).
    dust.update(dt, renderer.getDrawingBufferSize(viewSize).y, (camera.fov * Math.PI) / 180);
    renderer.render(scene, camera);
    frameMs = performance.now() - start;
  }

  return {
    ok: true,
    setTrack,
    render(state) {
      lastState = state;
      watchFrameRate();
      draw(state);
    },
    /** 마지막 그리기에 든 시간(ms, 측정용). */
    lastFrameMs() {
      return frameMs;
    },
    dispose() {
      observer.disconnect();
      viewport.disconnect();
      document.removeEventListener('visibilitychange', showAgain);
      clearTrack();
      dust.dispose();
      for (const car of cars) car.dispose();
      renderer.dispose();
      // 브라우저가 한 번에 여는 WebGL 컨텍스트 수에 한도가 있어, 시점을 오가며 쌓이지 않게 바로 돌려준다.
      renderer.forceContextLoss();
      canvas.remove();
    },
  };
}
