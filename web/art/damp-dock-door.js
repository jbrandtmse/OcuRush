// The damp weather: an open dock door with pale sheets of damp air drifting in, a fogged window, and boxes of cookies in the lamp's pool.
import { picture, rect, ellipse, path, polygon, group, circle, pool, box, pallet, pine, flakes } from './kit.js';

const SHADE = { filter: 'url(#shade)' };

export default picture(
  // the back wall and the ceiling
  rect('wall', 0, 0, 480, 300),
  group({}, [0, 60, 120, 180, 240, 300, 360, 420].map((x) => rect('apron', x + 10, 30, 2, 210, { opacity: 0.35 }))),
  rect('roof', 0, 0, 480, 30),
  // the open door: the cold dawn outside
  rect('sky-7', 200, 70, 180, 168),
  rect('sky-5', 200, 150, 180, 88),
  rect('sky-4', 200, 190, 180, 48),
  pine(246, 222, 74, 46),
  rect('snow-ground', 200, 216, 180, 22),
  group(SHADE, rect('bay-frame', 192, 62, 8, 178), rect('bay-frame', 380, 62, 8, 178), rect('bay-frame', 192, 62, 196, 8), rect('door', 200, 70, 180, 14), [1, 2, 3].map((i) => rect('slat', 200, 70 + i * 3.5, 180, 1.5))),
  // the floor, and the damp that has come in under the door
  rect('apron', 0, 238, 480, 62),
  rect('door', 0, 238, 480, 3),
  ellipse('sky-6', 252, 252, 54, 6),
  // the fogged window
  group(
    SHADE,
    rect('bay-frame', 36, 66, 108, 88),
    rect('window', 42, 72, 96, 76),
    rect('snow-cap', 34, 152, 112, 6, { rx: 3 }),
  ),
  rect('mist', 42, 72, 96, 76, { opacity: 0.6 }),
  rect('window', 62, 92, 12, 38, { rx: 6 }),
  rect('bay-frame', 88, 72, 4, 76),
  rect('bay-frame', 42, 108, 96, 4),
  group({}, [[104, 84, 2], [118, 100, 1.6], [100, 126, 1.8], [124, 132, 1.5], [112, 78, 1.4]].map(([x, y, r]) => circle('snow-cap', x, y, r, { opacity: 0.8 })), rect('snow-cap', 111, 100, 2, 22, { opacity: 0.7, rx: 1 })),
  // the damp air: pale, low sheets drifting in through the door and across the room
  path('mist', 'M196 112C232 98 270 124 306 110C342 96 372 116 390 106V128C360 140 330 122 296 134C262 146 226 126 196 138Z', { opacity: 0.26 }),
  path('mist', 'M120 188C160 174 204 200 252 186C298 172 340 196 392 182V212C348 226 304 204 256 216C206 228 164 204 120 218Z', { opacity: 0.3 }),
  path('mist', 'M70 232C112 220 152 240 198 228C244 216 286 238 330 226V250C290 262 246 242 200 252C154 262 112 244 70 254Z', { opacity: 0.26 }),
  path('mist', 'M232 150C262 142 296 158 330 150V166C296 176 264 162 232 170Z', { opacity: 0.22 }),
  // the lamp and the boxes of cookies in its pool
  rect('trunk', 329, 30, 2, 40),
  polygon('apron', [[316, 70], [344, 70], [353, 84], [307, 84]]),
  ellipse('warm-fill', 330, 86, 8, 3.4),
  polygon('warm-fill', [[318, 86], [342, 86], [392, 244], [268, 244]], { opacity: 0.13 }),
  pool(330, 256, 92, 15, 0.8),
  group(
    SHADE,
    box(286, 232, 40, 30),
    box(328, 238, 36, 24),
    box(298, 206, 36, 26),
    circle('rack', 306, 248, 6),
    circle('rack', 346, 252, 5.4),
    circle('rack', 316, 220, 5.4),
  ),
  circle('snow-cap', 304, 246, 1.2),
  circle('snow-cap', 308, 250, 1.2),
  circle('snow-cap', 344, 250, 1.1),
  circle('snow-cap', 314, 218, 1.1),
  pallet(380, 292, 90),
  flakes([[26, 30, 1.8], [160, 40, 1.4], [240, 20, 1.6], [420, 60, 1.8], [450, 180, 1.4], [30, 220, 1.6], [180, 262, 1.5], [400, 270, 1.6]]),
);
