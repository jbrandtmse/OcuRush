// The one motion module. It turns all CSS motion on (data-motion="on" on the root element; theme/motion.css
// applies only under it) and runs the snow on the #snow canvas, and it does neither while the visitor's system
// asks for reduced motion or the visitor has paused it with the #motion button (kept for the page load only, in no
// storage). It follows the media query's change event. It reads the flake color and the pace from
// the tokens (--color-snow, --motion-snow-pace), holds no color of its own, and writes no DOM attribute per frame.
//
// The snow is the owner's soft snow in four depths (adapted from docs/art/reference/reference-style-a.html):
// each flake has its own fall speed, a slow sway and a little wind. The table below is the drawing of that
// effect, not a token.

import { WORDS } from './view.js';

const QUERY = '(prefers-reduced-motion: reduce)';
const REF_AREA = 700 * 437;
const WIND = 14;
const MARGIN = 30;
const SPRITE = 64;
const STEPS = 12;
const DEPTHS = [
  { n: 120, r: [0.7, 1.2], v: [14, 26], o: [0.35, 0.65], sway: [2, 5] },
  { n: 70, r: [1.3, 2.2], v: [28, 44], o: [0.55, 0.85], sway: [3, 9] },
  { n: 22, r: [2.8, 4.6], v: [48, 70], o: [0.45, 0.7], sway: [6, 14] },
  { n: 4, r: [8, 12], v: [78, 104], o: [0.13, 0.22], sway: [9, 18] },
];

const root = document.documentElement;
const media = window.matchMedia(QUERY);
// The preference, read once here and then only from the change event: reading media.matches in a frame callback
// can consume the change before the event is queued, and the module would never hear of it.
let reduced = media.matches;
// The visitor's pause, for the page load. Pausing removes data-motion, so the snow, the twinkle, the lift and the fades all stop.
let paused = false;
const canvas = document.querySelector('#snow');
const button = document.querySelector('#motion');
const ctx = canvas ? canvas.getContext('2d') : null;

let flakes = [];
let width = 0;
let height = 0;
let sprite = null;
let pace = 1;
let origin = 0;
let frameId = 0;
let observer = null;

const rand = (range) => range[0] + Math.random() * (range[1] - range[0]);
const mod = (a, b) => ((a % b) + b) % b;

// One soft flake: stacked discs of the token color, each with an alpha step, so that the sum falls off like a
// Gaussian (as on the owner's pages) from the center to the rim.
function makeSprite(color) {
  const sheet = document.createElement('canvas');
  sheet.width = SPRITE;
  sheet.height = SPRITE;
  const c = sheet.getContext('2d');
  c.fillStyle = color;
  let covered = 0;
  for (let i = 0; i < STEPS; i++) {
    const rho = 1 - i / STEPS;
    const d = rho * 3;
    const want = Math.exp((-d * d) / 2);
    const alpha = Math.max(0, 1 - (1 - want) / (1 - covered));
    covered = want;
    c.globalAlpha = alpha;
    c.beginPath();
    c.arc(SPRITE / 2, SPRITE / 2, (SPRITE / 2) * rho, 0, Math.PI * 2);
    c.fill();
  }
  return sheet;
}

function readTokens() {
  const css = getComputedStyle(root);
  const color = css.getPropertyValue('--color-snow').trim();
  const value = parseFloat(css.getPropertyValue('--motion-snow-pace'));
  pace = Number.isFinite(value) && value > 0 ? value : 1;
  sprite = color ? makeSprite(color) : null;
}

// Sizes the canvas to the viewport (DPR capped at 2) and scatters the flakes, with counts scaled to the area.
// The canvas attributes are written only when the size changed, and a change of height alone (a mobile address
// bar) keeps the same flakes instead of scattering new ones; a flake that has wrapped may shift with the new height.
function build() {
  const rect = canvas.getBoundingClientRect();
  if (!rect.width || !rect.height) return;
  const dpr = Math.min(window.devicePixelRatio || 1, 2);
  const w = Math.round(rect.width * dpr);
  const h = Math.round(rect.height * dpr);
  if (canvas.width !== w) canvas.width = w;
  if (canvas.height !== h) canvas.height = h;
  const keep = flakes.length > 0 && rect.width === width;
  width = rect.width;
  height = rect.height;
  ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  if (keep) return;
  const k = Math.max(0.5, Math.min(1.25, width / 700));
  const scale = Math.max(0.35, Math.min(1.4, (width * height) / REF_AREA));
  flakes = [];
  DEPTHS.forEach((depth) => {
    const n = Math.max(1, Math.round(depth.n * scale));
    for (let j = 0; j < n; j++) {
      const v = rand(depth.v) * k;
      flakes.push({
        x0: Math.random() * (width + 2 * MARGIN),
        y0: Math.random() * (height + 2 * MARGIN),
        v,
        size: 6 * rand(depth.r) * k * 0.6,
        o: rand(depth.o),
        amp: rand(depth.sway) * k,
        freq: 0.12 + Math.random() * 0.28,
        phase: Math.random() * 2 * Math.PI,
        wind: (WIND * v) / 100,
      });
    }
  });
}

function clear() {
  if (!ctx) return;
  ctx.save();
  ctx.setTransform(1, 0, 0, 1, 0, 0);
  ctx.clearRect(0, 0, canvas.width, canvas.height);
  ctx.restore();
}

function draw(t) {
  if (!width || !sprite) return;
  const w = width + 2 * MARGIN;
  const h = height + 2 * MARGIN;
  ctx.clearRect(0, 0, width, height);
  for (const f of flakes) {
    const y = mod(f.y0 + f.v * t, h) - MARGIN;
    const x = mod(f.x0 + f.wind * t + f.amp * Math.sin(2 * Math.PI * f.freq * t + f.phase), w) - MARGIN;
    ctx.globalAlpha = f.o;
    ctx.drawImage(sprite, x - f.size / 2, y - f.size / 2, f.size, f.size);
  }
  ctx.globalAlpha = 1;
}

function frame(now) {
  frameId = 0;
  if (reduced || paused) return;
  draw(((now - origin) / 1000) * pace);
  frameId = requestAnimationFrame(frame);
}

function start() {
  if (!ctx) return;
  readTokens();
  build();
  if (!observer && typeof ResizeObserver === 'function') {
    observer = new ResizeObserver(() => {
      if (!reduced && !paused) build();
    });
    observer.observe(canvas);
  }
  origin = performance.now();
  if (!frameId) frameId = requestAnimationFrame(frame);
}

function stop() {
  if (frameId) {
    cancelAnimationFrame(frameId);
    frameId = 0;
  }
  clear();
}

// Motion is on exactly while the preference is not "reduce" and the visitor has not paused it. The button shows
// only while the preference allows motion, and its words say what pressing it does.
function apply() {
  if (button) {
    const text = paused ? WORDS.motionPlay : WORDS.motionPause;
    if (button.textContent !== text) button.textContent = text;
    if (button.hidden !== reduced) button.hidden = reduced;
  }
  if (reduced || paused) {
    stop();
    if (root.hasAttribute('data-motion')) root.removeAttribute('data-motion');
  } else {
    if (root.getAttribute('data-motion') !== 'on') root.setAttribute('data-motion', 'on');
    start();
  }
}

if (button) {
  button.addEventListener('click', () => {
    paused = !paused;
    apply();
  });
}

media.addEventListener('change', (event) => {
  reduced = event.matches;
  apply();
});
apply();
