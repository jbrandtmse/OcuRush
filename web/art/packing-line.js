// The day's board: the lit packing line with gift baskets, two small workers, a pallet of finished baskets and one empty place. Every
// basket holds the season's products: a candy cane, a gingerbread cookie and a chocolate Santa, small versions of the item pictures.
import { picture, rect, group, pool, box, pallet, basket, candyCane, gingerbread, chocolateSanta, worker, flakes, circle, interior, floor, lamp, SHADE } from './kit.js';

// A basket of the three products, standing side by side and rising above the rim (in the basket's units).
const packed = (x, y, scale) => basket(x, y, scale, [candyCane(-7.5, -9, 0.2), gingerbread(-0.2, -15, 0.15), chocolateSanta(6.1, -13.5, 0.17)]);

export default picture(
  // the back wall, its night windows and its panel lines
  interior(),
  group(SHADE, [40, 340].map((x) => group({}, rect('bay-frame', x, 48, 70, 44), rect('sky-7', x + 5, 53, 60, 34), circle('star', x + 18, 64, 1.2), circle('star', x + 48, 72, 1.1)))),
  // the floor
  floor(244),
  // the lamps over the line, and their light
  [130, 258].map((x) => lamp(x, 30, 60, 200, 56)),
  // two workers behind the line
  worker(98, 216, 1.55, 'red-fill'),
  worker(290, 216, 1.55, 'gold-fill'),
  // the line: a long table with baskets, and one empty place among them (at 258)
  group(
    SHADE,
    rect('steel', 36, 198, 330, 9, { rx: 2 }),
    rect('door', 42, 207, 318, 38),
    rect('trunk', 50, 245, 8, 12),
    rect('trunk', 340, 245, 8, 12),
  ),
  pool(200, 200, 150, 13, 0.85),
  group(SHADE, [66, 130, 194, 322].map((x) => packed(x, 198, 1.9))),
  // the pallet of finished baskets
  pallet(384, 268, 84),
  group(SHADE, box(390, 236, 34, 27), box(428, 240, 34, 23), box(396, 208, 30, 28)),
  group(SHADE, packed(407, 236, 1.5), packed(445, 240, 1.5), packed(411, 208, 1.4)),
  flakes([[24, 36, 1.8], [150, 18, 1.4], [230, 40, 1.6], [330, 24, 1.5], [440, 30, 1.8], [460, 150, 1.4], [26, 170, 1.6], [320, 274, 1.5], [140, 276, 1.6]]),
);
