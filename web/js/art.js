// The art module: fills each picture slot (figure[data-key="art"]) that the view leaves in #game. The drawings are trees from
// web/art; this module builds the SVG from a tree through an allowlist of tags and attributes, so a drawing cannot bring markup,
// script, links or style. A slot whose art id has no drawing shows the alt text from the catalog in a framed placeholder, and a slot
// with an unknown id stays empty (hidden). The module is loaded on its own, so that its failure cannot stop the game. It writes
// nothing when every slot already matches. A picture it draws above the focused control can push that control out of view; it
// then scrolls the control back into view (it never moves focus).
import catalog from '../art/catalog.json' with { type: 'json' };
import lateTruckBay from '../art/late-truck-bay.js';
import shortDatedShelf from '../art/short-dated-shelf.js';
import dampDockDoor from '../art/damp-dock-door.js';
import packingLine from '../art/packing-line.js';
import seasonResult from '../art/season-result.js';
import candyCane from '../art/candy-cane.js';
import gingerbreadCookie from '../art/gingerbread-cookie.js';
import chocolateSanta from '../art/chocolate-santa.js';
import giftBasket from '../art/gift-basket.js';

const SVG_NS = 'http://www.w3.org/2000/svg';

const DRAWINGS = {
  'late-truck-bay': lateTruckBay,
  'short-dated-shelf': shortDatedShelf,
  'damp-dock-door': dampDockDoor,
  'packing-line': packingLine,
  'season-result': seasonResult,
  'candy-cane': candyCane,
  'gingerbread-cookie': gingerbreadCookie,
  'chocolate-santa': chocolateSanta,
  'gift-basket': giftBasket,
};

const TAGS = new Set(['svg', 'g', 'rect', 'circle', 'ellipse', 'path', 'polygon']);
const ATTRIBUTES = new Set([
  'class', 'x', 'y', 'width', 'height', 'rx', 'ry', 'cx', 'cy', 'r', 'd', 'points', 'transform', 'opacity', 'filter',
  'fill-rule', 'stroke-width', 'stroke-linecap', 'viewBox', 'preserveAspectRatio',
]);
const FILTERS = new Set(['url(#shade)', 'url(#soft-blur)', 'url(#pool-blur)']);
const MAX_DEPTH = 12;

const isObject = (v) => v !== null && typeof v === 'object' && !Array.isArray(v);

const ENTRIES = new Map(Array.isArray(catalog) ? catalog.filter((e) => isObject(e) && typeof e.id === 'string' && typeof e.alt === 'string' && e.alt !== '').map((e) => [e.id, e]) : []);

// The SVG element of a tree node (and its children), or null when the node is not an allowed tag. Attributes and tags that are
// not allowed are skipped.
function build(tree, depth = 0) {
  if (!isObject(tree) || typeof tree.tag !== 'string' || !TAGS.has(tree.tag) || depth > MAX_DEPTH) return null;
  const el = document.createElementNS(SVG_NS, tree.tag);
  if (isObject(tree.attrs)) {
    for (const [name, value] of Object.entries(tree.attrs)) {
      if (!ATTRIBUTES.has(name) || (typeof value !== 'string' && typeof value !== 'number')) continue;
      const text = String(value);
      if (name === 'filter' && !FILTERS.has(text)) continue;
      el.setAttribute(name, text);
    }
  }
  if (Array.isArray(tree.children)) {
    for (const child of tree.children) {
      const made = build(child, depth + 1);
      if (made) el.appendChild(made);
    }
  }
  return el;
}

const isPicture = (tree) => isObject(tree) && tree.tag === 'svg';

// True when the slot already holds what its art id calls for.
function matches(figure, id, kind) {
  const kids = figure.children;
  if (kind === '') return kids.length === 0 && figure.textContent === '';
  return kids.length === 1 && kids[0].getAttribute('data-for') === id && kids[0].localName === kind;
}

// Brings the slot to what its art id calls for. True when it wrote to the slot.
function fill(figure) {
  const id = figure.getAttribute('data-art') ?? '';
  const entry = ENTRIES.get(id);
  const kind = !entry ? '' : isPicture(DRAWINGS[id]) ? 'svg' : 'p';
  if (matches(figure, id, kind)) return false;
  figure.replaceChildren();
  if (kind === 'svg') {
    const svg = build(DRAWINGS[id]);
    if (!svg) return true;
    svg.setAttribute('role', 'img');
    svg.setAttribute('aria-label', entry.alt);
    svg.setAttribute('data-for', id);
    figure.appendChild(svg);
  } else if (kind === 'p') {
    const note = document.createElement('p');
    note.setAttribute('data-for', id);
    note.textContent = entry.alt;
    figure.appendChild(note);
  }
  return true;
}

// True when the element's box lies wholly inside the viewport.
function inView(el) {
  const box = el.getBoundingClientRect();
  return box.top >= 0 && box.bottom <= document.documentElement.clientHeight;
}

// Fills every slot under root. When the focused control under root was in view before and a slot it filled pushed the control
// out of view, scrolls the control back into view by the least distance.
function scan(root) {
  const active = document.activeElement;
  const focused = active instanceof HTMLElement && root.contains(active) && inView(active) ? active : null;
  let wrote = false;
  for (const figure of root.querySelectorAll('figure[data-key="art"]')) wrote = fill(figure) || wrote;
  if (wrote && focused && !inView(focused)) focused.scrollIntoView({ block: 'nearest' });
}

const game = document.getElementById('game');
if (game) {
  scan(game);
  new MutationObserver(() => scan(game)).observe(game, { childList: true, subtree: true, attributes: true, attributeFilter: ['data-art'] });
}
