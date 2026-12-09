// The short-dated shelf: inside the storeroom, a nearly bare shelf with one lot of candy boxes left under a lamp, and a red tag on it.
import { picture, rect, ellipse, path, polygon, group, circle, pool, box, pallet, flakes } from './kit.js';

const SHADE = { filter: 'url(#shade)' };

export default picture(
  // the back wall, its night window and its panel lines
  rect('wall', 0, 0, 480, 300),
  group({}, [0, 60, 120, 180, 240, 300, 360, 420].map((x) => rect('apron', x + 10, 30, 2, 210, { opacity: 0.35 }))),
  rect('roof', 0, 0, 480, 32),
  group(
    SHADE,
    rect('bay-frame', 30, 50, 96, 80),
    rect('sky-7', 36, 56, 84, 68),
    circle('star', 52, 70, 1.4),
    circle('star', 98, 82, 1.2),
    circle('star', 76, 64, 1),
    rect('bay-frame', 76, 56, 4, 68),
    rect('snow-cap', 28, 128, 100, 6, { rx: 3 }),
  ),
  // the floor
  rect('apron', 0, 238, 480, 62),
  rect('door', 0, 238, 480, 3),
  // the shelf: steel uprights and beams, mostly bare
  rect('apron', 156, 62, 288, 176, { opacity: 0.35 }),
  group(
    SHADE,
    [150, 298, 444].map((x) => rect('steel', x, 60, 6, 180)),
    [104, 158, 212].map((y) => rect('steel', 150, y, 300, 6)),
  ),
  rect('box-shade', 184, 100, 46, 4),
  group({}, rect('door', 188, 190, 46, 22, { rx: 2 }), rect('apron', 192, 194, 38, 18, { rx: 1 })),
  rect('box-shade', 250, 207, 36, 5),
  // the lamp over the one lot that is left
  rect('trunk', 344, 32, 2, 26),
  polygon('apron', [[331, 58], [359, 58], [368, 72], [322, 72]]),
  polygon('warm-fill', [[334, 72], [356, 72], [398, 156], [292, 156]], { opacity: 0.14 }),
  ellipse('warm-fill', 345, 74, 8, 3.4),
  pool(345, 140, 66, 40, 0.55),
  // the lot of candy, on the middle shelf, with its red tag
  group(
    SHADE,
    rect('gold-fill', 316, 130, 28, 28),
    rect('red-fill', 316, 140, 28, 4),
    rect('gold-fill', 346, 138, 26, 20),
    rect('red-fill', 346, 145, 26, 3.4),
    rect('gold-fill', 324, 114, 22, 16),
    rect('red-fill', 332, 114, 4, 16),
  ),
  path('wire', 'M366 140C362 132 358 130 352 132'),
  group(SHADE, polygon('red-fill', [[360, 140], [376, 140], [376, 160], [368, 167], [360, 160]]), circle('snow-cap', 368, 146, 2)),
  // a bare pallet with one stray box, in front
  pallet(30, 292, 100),
  box(52, 262, 28, 25),
  flakes([[22, 40, 1.8], [150, 20, 1.4], [226, 150, 1.6], [412, 70, 1.8], [458, 226, 1.5], [300, 270, 1.6], [96, 190, 1.4], [270, 40, 1.4]]),
);
