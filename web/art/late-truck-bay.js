// The late truck: a lit, empty bay on untouched snow at dawn, and the delivery truck small and far off down the road.
import { picture, sky, stars, hill, pine, snow, bank, wallAndRoof, bay, pool, truck, flakes, rect, path, polygon, group } from './kit.js';

export default picture(
  sky(418, 196),
  stars(),
  hill('sky-4', 'M290 204C318 182 350 172 384 181C402 186 412 191 424 189C446 185 462 171 484 166V244H290Z'),
  hill('sky-5', 'M312 216C338 200 372 197 398 205C412 209 432 206 484 192V250H312Z'),
  snow('M-4 226H326C350 224 382 217 410 207H430C446 211 466 212 484 206V304H-4Z'),
  polygon('road', [[411, 207], [427, 207], [478, 304], [382, 304]]),
  truck(419, 207.5, 0.3),
  pine(346, 228, 92, 58),
  pine(458, 246, 96, 58),
  pine(490, 262, 150, 90),
  // the warehouse
  wallAndRoof(-4, 86, 332, 138),
  group({}, [20, 62, 236, 278].map((x) => rect('window', x, 100, 26, 12, { rx: 2 }))),
  bay(0, 124, 84, 82, false),
  bay(238, 124, 82, 82, false),
  // the lit bay is empty: bare racks, a bare floor
  bay(116, 120, 104, 86, true),
  group({}, [128, 166, 206].map((x) => rect('rack', x, 134, 3, 68)), [158, 182].map((y) => rect('rack', 122, y, 92, 3))),
  rect('box-shade', 128, 198, 88, 3),
  rect('door', -4, 206, 332, 18),
  rect('steel', -4, 206, 332, 2.2),
  // untouched snow in front of the bay, warmed by its light
  polygon('warm-fill', [[116, 224], [220, 224], [292, 300], [44, 300]], { opacity: 0.2 }),
  pool(168, 236, 78, 11, 0.8),
  path('snow-shade', 'M16 262C46 254 82 256 110 264C80 262 48 264 16 270Z'),
  path('snow-shade', 'M250 252C276 246 306 248 330 256C304 254 276 256 250 258Z'),
  bank('M-4 276C40 264 96 266 140 280C168 288 192 296 206 304H-4Z'),
  bank('M270 304C290 290 330 284 366 288C386 290 400 296 410 304Z'),
  flakes([[30, 40, 1.8], [118, 90, 1.5], [200, 30, 1.8], [286, 74, 1.4], [352, 120, 1.8], [64, 150, 1.4], [260, 190, 1.6], [440, 90, 1.8], [150, 262, 1.5], [396, 236, 1.6]]),
);
