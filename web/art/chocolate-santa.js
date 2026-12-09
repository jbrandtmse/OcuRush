// A chocolate Santa in a round badge: the kit's plain molded figure in three tones of chocolate, with a round belly, a belt, a bearded
// face and a pointed hood with a bobble. No wrapper and no print.
import { item, ellipse, chocolateSanta } from './kit.js';

export default item(
  ellipse('apron', 48, 82, 21, 3.6, { opacity: 0.6 }),
  chocolateSanta(48, 48, 1),
);
