// The shared cut-paper parts of the pictures. Pure functions: each returns a picture tree, a node { tag, attrs, children }, and
// touches no DOM. Every part paints by class (web/theme/frame.css), so the kit holds no color. js/art.js turns a tree into SVG
// and keeps only the tags and attributes it allows.

export const WIDTH = 480;
export const HEIGHT = 300;

// The soft shadow under a sheet of paper (the frame's filter #shade), for a group's attrs.
export const SHADE = { filter: 'url(#shade)' };
const round = (v) => Math.round(v * 100) / 100;
const flat = (list) => list.flat(Infinity).filter(Boolean);

export const node = (tag, attrs = {}, ...kids) => ({ tag, attrs, children: flat(kids) });
export const group = (attrs, ...kids) => node('g', attrs, ...kids);
export const rect = (cls, x, y, width, height, more) => node('rect', { class: cls, x, y, width, height, ...more });
export const circle = (cls, cx, cy, r, more) => node('circle', { class: cls, cx, cy, r, ...more });
export const ellipse = (cls, cx, cy, rx, ry, more) => node('ellipse', { class: cls, cx, cy, rx, ry, ...more });
export const path = (cls, d, more) => node('path', { class: cls, d, ...more });
export const polygon = (cls, points, more) => node('polygon', { class: cls, points: points.map(([x, y]) => `${round(x)},${round(y)}`).join(' '), ...more });

// A sheet of paper with its soft shadow.
export const sheet = (cls, d) => path(cls, d, SHADE);

// The picture: the root svg of a 480 by 300 frame.
export const picture = (...layers) => node('svg', { viewBox: `0 0 ${WIDTH} ${HEIGHT}` }, ...layers);

// The sky as a paper light box: a gold horizon, a soft glow, and nine darker sheets with a round hole cut over the lighter one.
const SHEET_RADII = [21, 41, 65, 93, 127, 167, 215, 273, 337];
export function sky(cx, cy) {
  const sheets = SHEET_RADII.map((r, i) =>
    path(`sheet sky-${i + 2}`, `M-30-30H510V330H-30ZM${cx - r} ${cy}a${r} ${r} 0 1 0 ${2 * r} 0a${r} ${r} 0 1 0 ${-2 * r} 0Z`, { ...SHADE, 'fill-rule': 'evenodd' }),
  );
  return group({}, rect('sky-1', 0, 0, WIDTH, HEIGHT), circle('star', cx, cy, 24, { filter: 'url(#soft-blur)' }), sheets);
}

// A few stars high in the night, as small round dots, and one crescent moon.
export function stars() {
  const dots = [[18, 22, 1.2], [46, 50, 0.8], [150, 18, 1], [190, 40, 0.8], [232, 14, 1.2], [268, 36, 0.8], [310, 20, 1], [338, 50, 0.7], [372, 18, 1], [430, 30, 0.8], [462, 14, 1.1], [66, 12, 0.7], [212, 56, 0.6], [24, 54, 0.6]];
  return group({}, dots.map(([x, y, r]) => circle('star', x, y, r)), path('star', 'M112 18a14 14 0 1 0 11 22a11.4 11.4 0 0 1-11-22z', SHADE));
}

// A ridge of hills: a sheet in one of the far sky tones.
export const hill = (cls, d) => sheet(cls, d);

// A pine cut from three stacked tiers of paper with a cap of snow on each. cx and base are the middle and the foot.
export function pine(cx, base, h, w) {
  const tip = base - h;
  const tiers = [0, 1, 2].map((i) => {
    const top = tip + i * 0.255 * h;
    const tall = 0.49 * h;
    const half = (w / 2) * (0.7 + 0.15 * i);
    const cap = [[0, -1], [0.42, 0.43], [0.12, 0.3], [-0.14, 0.45], [-0.42, 0.4]].map(([a, b]) => [cx + a * half, top + b * tall]);
    return [polygon(i === 1 ? 'pine' : 'pine-dark', [[cx, top], [cx + half, top + tall], [cx - half, top + tall]]), polygon('snow-cap', cap)];
  });
  return group(SHADE, rect('trunk', cx - w * 0.07, base - h * 0.12, w * 0.14, h * 0.12), tiers);
}

// The snow of the ground and the bank in front of it: sheets given as paths.
export const snow = (d) => sheet('snow-ground', d);
export const bank = (d) => sheet('bank', d);

// A wall of the warehouse and its roof, with a cap of snow along the ridge.
export function wallAndRoof(x, y, width, height, roofHeight = 22) {
  const right = x + width;
  const ridge = y - roofHeight;
  const lip = 14;
  return group(
    SHADE,
    rect('wall', x, y, width, height),
    path('roof', `M${x - lip} ${y + 2}L${x + 8} ${ridge}H${right - 8}L${right + lip} ${y + 2}Z`),
    path('snow-cap', `M${x + 4} ${ridge + 2}H${right - 4}Q${right} ${ridge + 2} ${right - 2} ${ridge + 10}H${x + 2}Q${x} ${ridge + 2} ${x + 4} ${ridge + 2}Z`),
  );
}

// A bay door in its frame, on the wall at (x, y): lit (warm inside, with a light over it) or dark (a shut door with slats).
export function bay(x, y, width, height, lit) {
  const inner = lit
    ? [rect('warm-fill', x + 6, y + 6, width - 12, height - 6), path('gold-fill', `M${x} ${y}H${x + width}L${x + width - 8} ${y + 6}H${x + 8}Z`)]
    : [rect('door', x + 4, y + 4, width - 8, height - 4), [1, 2, 3, 4].map((i) => rect('slat', x + 4, y + 4 + (i * (height - 8)) / 5, width - 8, 1.5))];
  return group({}, rect('bay-frame', x, y, width, height), inner);
}

// The inside of the warehouse: the back wall with its panel lines, and the ceiling, `ceiling` units tall.
export const interior = (ceiling = 30) => [
  rect('wall', 0, 0, WIDTH, HEIGHT),
  group({}, [0, 60, 120, 180, 240, 300, 360, 420].map((x) => rect('apron', x + 10, 30, 2, 210, { opacity: 0.35 }))),
  rect('roof', 0, 0, WIDTH, ceiling),
];

// The floor of a room from y down, with a strip along its edge.
export const floor = (y) => [rect('apron', 0, y, WIDTH, HEIGHT - y), rect('door', 0, y, WIDTH, 3)];

// A lamp hanging over x: a cord from top, the shade at shadeTop, the bulb, and a soft cone of light that spreads to x +/- spread at
// floorY.
export const lamp = (x, top, shadeTop, floorY, spread) => [
  rect('trunk', x - 1, top, 2, shadeTop - top),
  polygon('apron', [[x - 14, shadeTop], [x + 14, shadeTop], [x + 23, shadeTop + 14], [x - 23, shadeTop + 14]]),
  ellipse('warm-fill', x, shadeTop + 16, 8, 3.4),
  polygon('warm-fill', [[x - 12, shadeTop + 16], [x + 12, shadeTop + 16], [x + spread, floorY], [x - spread, floorY]], { opacity: 0.13 }),
];

// A pool of warm light on snow or floor: a soft blurred ellipse.
export const pool = (cx, cy, rx, ry, opacity = 0.7) => ellipse('warm-fill', cx, cy, rx, ry, { opacity, filter: 'url(#pool-blur)' });

// A box of cardboard with a strip of tape.
export const box = (x, y, width, height) => group({}, rect('box', x, y, width, height), rect('box-shade', x, y + height * 0.28, width, Math.max(2, height * 0.12)));

// A pallet of boards, x to x + width, resting on y.
export const pallet = (x, y, width) => group({}, rect('rack', x, y - 5, width, 3), rect('rack', x + 2, y - 2, 6, 2), rect('rack', x + width / 2 - 3, y - 2, 6, 2), rect('rack', x + width - 8, y - 2, 6, 2));

// A worker, feet at (x, y), about 42 units tall at scale 1: boots, coat, a beanie. coat is a paint class (red-fill or gold-fill).
export function worker(x, y, scale, coat) {
  return group(
    { transform: `translate(${x} ${y}) scale(${scale})` },
    rect('trunk', -5, -14, 4.2, 14),
    rect('trunk', 0.8, -14, 4.2, 14),
    rect(coat, -6.5, -31, 13, 19, { rx: 2.5 }),
    rect(coat, -9, -29, 3.4, 12, { rx: 1.7 }),
    rect(coat, 5.6, -29, 3.4, 12, { rx: 1.7 }),
    rect('snow-cap', -4, -31.5, 8, 2.4),
    circle('skin', 0, -35.5, 4.4),
    path('snow-cap', 'M-5 -37a5 5 0 0 1 10 0z'),
    circle('snow-cap', 0, -42.4, 1.7),
  );
}

// A gift basket, its foot at (x, y): a woven basket with a handle and a red ribbon and, when filled, a red apple, a snowy cookie and a
// pine sprig; filled = false draws the basket empty.
export function basket(x, y, scale, filled = true) {
  return group(
    { transform: `translate(${x} ${y}) scale(${scale})` },
    path('handle', 'M-7 -9a7 9 0 0 1 14 0', { 'stroke-width': 1.6, 'stroke-linecap': 'round' }),
    path('rack', 'M-9.5 -10H9.5L7.2 0H-7.2Z'),
    filled && [
      circle('red-fill', -4.4, -12.4, 3),
      circle('snow-cap', 0.4, -13.4, 3),
      circle('pine', 4.6, -12.2, 2.8),
    ],
    rect('red-fill', -8.7, -6.2, 17.4, 2.4),
  );
}

// A delivery truck facing right, wheels on (x, y). loaded is a flatbed with a stack of boxes, else a closed box truck.
export function truck(x, y, scale, loaded = false) {
  const bed = loaded
    ? [rect('steel', -34, -9, 40, 4), box(-31, -21, 14, 12), box(-16, -18, 12, 9), box(-26, -31, 12, 10), rect('red-fill', -26, -27, 12, 2.2), rect('red-fill', -31, -17, 14, 2.2)]
    : [rect('bank', -34, -26, 40, 21, { rx: 1.5 }), rect('steel', -34, -9, 40, 3)];
  return group(
    { transform: `translate(${x} ${y}) scale(${scale})` },
    group(SHADE, bed, path('red-fill', 'M6 -5V-22H17L24 -13V-5Z'), path('wall', 'M10 -19H16L20.5 -13H10Z')),
    circle('trunk', -22, -3.4, 5),
    circle('trunk', 14, -3.4, 5),
    circle('snow-cap', -22, -3.4, 1.9),
    circle('snow-cap', 14, -3.4, 1.9),
  );
}

// A wreath, middle at (x, y): a ring of pine with a red bow.
export const wreath = (x, y, r) => group({}, circle('pine', x, y, r), circle('wall', x, y, r * 0.5), circle('red-fill', x - r * 0.45, y - r * 0.82, r * 0.22), circle('red-fill', x + r * 0.45, y - r * 0.82, r * 0.22));

// A few flakes of still snow in front of everything: [x, y, radius] each.
export const flakes = (list) => group({}, list.map(([x, y, r]) => circle('flake', x, y, r, { opacity: 0.9 })));
