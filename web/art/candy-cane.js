// A candy cane in a round badge: a thick white crook with red stripe sheets and a sprig of evergreen tied below the crook.
import { item, group, candyCane, sprig } from './kit.js';

export default item(group({ transform: 'rotate(14 48 48)' }, candyCane(35, 75.5, 1), sprig(35, 51.5, 0.8)));
