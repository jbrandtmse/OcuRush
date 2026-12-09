// The season's end: the warehouse under fresh snow at dawn, a loaded truck pulling away from the lit bay, wrapped boxes on the dock,
// evergreens and a wreath.
import { picture, sky, stars, hill, pine, snow, bank, wallAndRoof, bay, pool, truck, wreath, flakes, rect, path, polygon, group } from './kit.js';

const SHADE = { filter: 'url(#shade)' };
const gift = (x, y, w, h) => group({}, rect('box', x, y, w, h), rect('red-fill', x + w / 2 - 2, y, 4, h), rect('red-fill', x, y + h / 2 - 2, w, 4));

export default picture(
  sky(54, 206),
  stars(),
  hill('sky-4', 'M-4 204C60 180 130 174 200 188C280 204 360 182 484 172V262H-4Z'),
  hill('sky-5', 'M-4 222C80 204 170 208 250 216C340 226 420 204 484 200V272H-4Z'),
  pine(92, 238, 64, 38),
  pine(458, 236, 88, 54),
  snow('M-4 230H484V304H-4Z'),
  // the warehouse and its lit bay
  wallAndRoof(110, 130, 300, 100),
  group({}, [358, 384].map((x) => rect('window', x, 150, 20, 12, { rx: 2 })), [120, 146, 172].map((x) => rect('window', x, 144, 18, 10, { rx: 2 }))),
  bay(120, 156, 80, 64, false),
  bay(272, 154, 80, 66, true),
  wreath(312, 142, 8),
  rect('door', 110, 220, 300, 12),
  rect('steel', 110, 220, 300, 2),
  // the wrapped boxes on the dock
  group(SHADE, gift(124, 202, 24, 18), gift(152, 206, 18, 14), gift(176, 200, 22, 20)),
  // fresh snow in front of the bay, warmed by its light, and the tracks of the truck
  polygon('warm-fill', [[272, 232], [352, 232], [380, 300], [250, 300]], { opacity: 0.18 }),
  pool(312, 240, 66, 9, 0.8),
  path('snow-shade', 'M330 244C354 252 372 258 392 262V266C372 264 352 258 326 250Z'),
  path('snow-shade', 'M316 250C344 262 368 270 392 274V278C366 276 342 268 312 256Z'),
  truck(424, 272, 1.2, true),
  bank('M-4 282C40 268 100 270 150 284C180 292 206 298 222 304H-4Z'),
  bank('M250 304C270 292 306 288 340 292C360 295 372 300 380 304Z'),
  pine(2, 300, 112, 64),
  flakes([[30, 40, 1.8], [120, 80, 1.5], [210, 24, 1.8], [300, 70, 1.4], [372, 110, 1.8], [450, 60, 1.5], [90, 210, 1.4], [260, 200, 1.6], [420, 220, 1.5], [180, 270, 1.6]]),
);
