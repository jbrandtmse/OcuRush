// The day's board: the lit packing line with gift baskets, two small workers, a pallet of finished baskets and one empty place.
import { picture, rect, ellipse, polygon, group, pool, box, pallet, basket, worker, flakes, circle } from './kit.js';

const SHADE = { filter: 'url(#shade)' };
const lamp = (x) => [rect('trunk', x - 1, 30, 2, 30), polygon('apron', [[x - 14, 60], [x + 14, 60], [x + 24, 74], [x - 24, 74]]), ellipse('warm-fill', x, 76, 9, 3.4), polygon('warm-fill', [[x - 12, 78], [x + 12, 78], [x + 56, 200], [x - 56, 200]], { opacity: 0.13 })];

export default picture(
  // the back wall, its night windows and its panel lines
  rect('wall', 0, 0, 480, 300),
  group({}, [0, 60, 120, 180, 240, 300, 360, 420].map((x) => rect('apron', x + 10, 30, 2, 210, { opacity: 0.35 }))),
  rect('roof', 0, 0, 480, 30),
  group(SHADE, [40, 340].map((x) => group({}, rect('bay-frame', x, 48, 70, 44), rect('sky-7', x + 5, 53, 60, 34), circle('star', x + 18, 64, 1.2), circle('star', x + 48, 72, 1.1)))),
  // the floor
  rect('apron', 0, 244, 480, 56),
  rect('door', 0, 244, 480, 3),
  // the lamps over the line, and their light
  [130, 258].map(lamp),
  // two workers behind the line
  worker(98, 216, 1.55, 'red-fill'),
  worker(290, 216, 1.55, 'gold-fill'),
  // the line: a long table with baskets, and an empty place
  group(
    SHADE,
    rect('steel', 36, 198, 330, 9, { rx: 2 }),
    rect('door', 42, 207, 318, 38),
    rect('trunk', 50, 245, 8, 12),
    rect('trunk', 340, 245, 8, 12),
  ),
  pool(200, 200, 150, 13, 0.85),
  group(SHADE, [66, 130, 194, 322].map((x) => basket(x, 198, 1.9)), basket(258, 198, 1.9, false)),
  // the pallet of finished baskets
  pallet(384, 268, 84),
  group(SHADE, box(390, 236, 34, 27), box(428, 240, 34, 23), box(396, 208, 30, 28)),
  group(SHADE, basket(407, 236, 1.5), basket(445, 240, 1.5), basket(411, 208, 1.4)),
  flakes([[24, 36, 1.8], [150, 18, 1.4], [230, 40, 1.6], [330, 24, 1.5], [440, 30, 1.8], [460, 150, 1.4], [26, 170, 1.6], [320, 274, 1.5], [140, 276, 1.6]]),
);
