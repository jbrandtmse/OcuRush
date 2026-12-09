// A chocolate Santa in a round badge: a plain molded figure in three tones of chocolate, with a round belly, a belt, a bearded face and
// a pointed hood with a bobble. No wrapper and no print.
import { item, ellipse, path, rect, circle, group, SHADE } from './kit.js';

export default item(
  ellipse('apron', 48, 82, 21, 3.6, { opacity: 0.6 }),
  // the round belly, its belt and buckle, and two buttons
  group(SHADE, path('choc', 'M29 81C24 62 31 47 48 45C65 47 72 62 67 81Z')),
  rect('choc-dark', 29, 64, 38, 5.6),
  rect('choc-light', 43.4, 62.6, 9.2, 8.4, { rx: 1.4 }),
  rect('choc-dark', 45.4, 64.6, 5.2, 4.4),
  circle('choc-dark', 48, 57, 1.9),
  circle('choc-dark', 48, 75, 1.9),
  // the beard, the face with its eyes and moustache
  group(SHADE, path('choc-light', 'M36.4 38C35 56 44 60 48 60C52 60 61 56 59.6 38Z')),
  path('choc', 'M40 38h16v5.4q-8 3-16 0z'),
  circle('choc-dark', 44.2, 40.6, 1.3),
  circle('choc-dark', 51.8, 40.6, 1.3),
  path('choc-light', 'M48 44.6c-3-2.2-7-1-7.6 1.6c3 1.6 5.6 1 7.6-.4c2 1.4 4.6 2 7.6.4c-.6-2.6-4.6-3.8-7.6-1.6z'),
  // the pointed hood, its brim and its bobble
  group(SHADE, path('choc', 'M36.6 34C39 19 51 11 63 15.6C57.6 18 59 27 60.4 34Z')),
  group(SHADE, rect('choc-light', 33.6, 31.4, 28.8, 7.6, { rx: 3.8 }), circle('choc-light', 64, 15, 5.2)),
);
