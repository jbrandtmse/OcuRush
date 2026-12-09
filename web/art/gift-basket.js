// A gift basket in a round badge: the kit basket, filled with a candy cane, a gingerbread cookie and a wrapped box, under a red bow.
import { item, basket, candyCane, gingerbread, gift, bow, group } from './kit.js';

export default item(
  basket(48, 80, 2.8, [
    candyCane(-8.5, -9, 0.16),
    gingerbread(0.5, -13.3, 0.115),
    // the wrapped box is drawn at 26 by 22 and scaled to the basket's units
    group({ transform: 'translate(4 -9.3) scale(0.15)' }, gift(0, -22, 26, 22)),
  ]),
  bow(48, 22, 0.8),
);
