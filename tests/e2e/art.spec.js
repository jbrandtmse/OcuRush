// Stories 4.4 and 4.5, the art catalog, the key pictures and the four item pictures: the catalog lists exactly the art ids of the
// content and is served as JSON, each picture is drawn on its slot with its alt text and token paint only, an undrawn id shows its alt
// in a framed placeholder, the game plays when any part of the art fails, a failed scene shows no picture, a new picture fades in over
// --motion-scene (none under reduced motion), a quiet poll changes nothing, a picture drawn above the focused control leaves that
// control in view, and a live season shows each real scene, board and result with its picture. No scene renders without its picture
// or its alt text: over the fixture states drawn and undrawn, over every scene file of the content, and over a real season. The kit
// parts the item pictures share leave the packing-line and season-result trees as pinned, the gift basket holds the contents its
// alt text names, the day board's baskets hold the three products at a readable size, and the chocolate Santa badge draws the same
// shapes through its kit part (Story 4.5b). Failure messages hold ids, keys and counts only, never a page text.
import crypto from 'node:crypto';
import fs from 'node:fs';
import { pathToFileURL } from 'node:url';
import path from 'node:path';
import { test, expect, serveFixtures, fixture, openOnScene, hold, routeUndrawn } from './support.js';
import { clearSeat } from '../contract/stack.js';

const REPO = path.join(import.meta.dirname, '..', '..');
const CATALOG_FILE = path.join(REPO, 'web', 'art', 'catalog.json');
const readCatalog = () => JSON.parse(fs.readFileSync(CATALOG_FILE, 'utf8'));
const IDS = JSON.parse(fs.readFileSync(path.join(REPO, 'content', 'art-ids.json'), 'utf8'));
const ALT = Object.fromEntries(readCatalog().map((e) => [e.id, e.alt]));
const LICENSES = ['MIT', 'BSD-2-Clause', 'BSD-3-Clause', 'Apache-2.0', 'ISC', '0BSD'];
const FIGURE = 'figure[data-key="art"]';
// the item pictures: a 96 by 96 badge each; every other id is a 480 by 300 scene picture
const ITEM_IDS = ['candy-cane', 'gingerbread-cookie', 'chocolate-santa', 'gift-basket'];
const NEXT_DAY = '#game button[data-key="next-day"]';
const ENABLED = '#game button[data-option]:not([aria-disabled="true"])';

async function open(page, plan) {
  const serve = await serveFixtures(page, plan);
  await page.goto('/ocurush/');
  return serve;
}

// Counts the DOM mutations under body from now on; the returned function reads the count.
async function countMutations(page) {
  await page.evaluate(() => {
    window.__mutations = 0;
    new MutationObserver((list) => {
      window.__mutations += list.length;
    }).observe(document.body, { subtree: true, childList: true, attributes: true, characterData: true });
  });
  return () => page.evaluate(() => window.__mutations);
}

// True when the svg on the locator has the catalog alt of <id> as its aria-label (compared here, so no alt text is printed).
async function labeled(svg, id) {
  await expect(svg).toHaveCount(1);
  return (await svg.getAttribute('aria-label')) === ALT[id];
}

// On a live stack: chooses the first enabled option until none is left (at most 10), each time waiting for that scene's outcome.
async function playScenes(page) {
  const enabled = page.locator(ENABLED);
  for (let i = 0; i < 10 && (await enabled.count()) > 0; i++) {
    const first = enabled.first();
    const scene = await first.getAttribute('data-scene');
    await first.click();
    await expect(page.locator(`[data-key="scene:${scene}"] [data-key="outcome"]`)).toBeVisible({ timeout: 30000 });
  }
}

// On a live stack: presses Next day until the advance is not answered busy (at most 10 times, 1 second apart); expects a 200.
async function advanceDay(page) {
  const nextDay = page.locator(NEXT_DAY);
  await expect(nextDay).toBeVisible({ timeout: 30000 });
  for (let tries = 0; tries < 10; tries++) {
    const advanced = page.waitForResponse((r) => r.request().method() === 'POST' && new URL(r.url()).pathname === '/ocurush/api/day/advance');
    await nextDay.click();
    const answer = await advanced;
    if (answer.status() !== 409 || (await answer.json().catch(() => null))?.error?.code !== 'busy') {
      expect(answer.status(), 'the Next day answer').toBe(200);
      return;
    }
    await new Promise((resolve) => setTimeout(resolve, 1000));
  }
  throw new Error('Next day was always answered busy');
}

// The fixture state-scenes with its first scene's art id set to <id> (null for none).
function sceneWith(id) {
  const state = fixture('state-scenes');
  state.scenes[0].art = id;
  return { status: 200, body: state };
}

const sceneKey = (state) => `[data-key="scene:${state.body.scenes[0].id}"]`;

// True when the figure of <scope> holds exactly one visible svg[role=img] whose aria-label is the catalog alt of <id>, or a visible p
// whose text is that alt (compared here, so no alt text is printed).
async function shownWithAlt(page, scope, id) {
  const figure = page.locator(`${scope} ${FIGURE}`);
  const svg = figure.locator('svg[role="img"]');
  const note = figure.locator('p');
  const drawn = (await svg.count()) === 1 && (await note.count()) === 0 && (await svg.isVisible()) && (await svg.getAttribute('aria-label')) === ALT[id];
  const placed = (await svg.count()) === 0 && (await note.count()) === 1 && (await note.isVisible()) && (await note.textContent()) === ALT[id];
  return drawn || placed;
}

test.describe('the catalog', () => {
  test('lists exactly the art ids of the content, each with alt text, source and an allowed license, and a drawing module', () => {
    const catalog = readCatalog();
    const ids = catalog.map((e) => e.id);
    expect(new Set(ids).size, 'duplicate ids').toBe(ids.length);
    expect([...ids].sort()).toEqual([...IDS].sort());
    const bad = catalog.filter(
      (e) => !(typeof e.alt === 'string' && /^[A-Z][^.!?0-9]*\.$/.test(e.alt) && /^[\x20-\x7e]+$/.test(e.alt) && typeof e.source === 'string' && e.source !== '' && LICENSES.includes(e.license)),
    );
    expect(bad.map((e) => e.id)).toEqual([]);
    const drawings = fs
      .readdirSync(path.join(REPO, 'web', 'art'))
      .filter((f) => f.endsWith('.js') && f !== 'kit.js')
      .map((f) => f.slice(0, -3));
    expect(drawings.sort()).toEqual([...IDS].sort());
  });

  test('holds the nine alt texts of the lead rulings byte for byte, each from this repository under MIT', () => {
    const ruled = {
      'late-truck-bay': 'A loading bay stands lit and empty at dawn while the truck it waits for is still far off down the snowy road.',
      'short-dated-shelf': 'A storeroom shelf is nearly bare, and the one lot of candy left on it carries a red tag because it expires soon.',
      'damp-dock-door': 'Damp air drifts in through an open dock door and fogs the window, right next to boxes of cookies that spoil in the damp.',
      'packing-line': 'Workers pack holiday gift baskets of candy canes, gingerbread cookies and chocolate Santas along a lit packing line at the end of the day, with one place on the line still waiting for its basket.',
      'season-result': 'The warehouse rests under fresh snow at the end of the week, with a loaded truck pulling away from the lit bay and a few wrapped boxes left on the dock.',
      'candy-cane': 'A red and white striped candy cane with a sprig of evergreen tied below its crook.',
      'gingerbread-cookie': 'A gingerbread cookie shaped like a person, with white icing at its hands and feet and two candy buttons.',
      'chocolate-santa': 'A plain molded dark chocolate Santa figure with a round belly, a belt and a pointed hood.',
      'gift-basket': 'A woven gift basket under a red bow, filled with a candy cane, a gingerbread cookie and a small wrapped box.',
    };
    const entries = Object.fromEntries(readCatalog().map((e) => [e.id, e]));
    expect(Object.keys(ruled).filter((id) => entries[id]?.alt !== ruled[id]), 'ids whose alt text is not the ruled text').toEqual([]);
    expect(Object.keys(ruled).filter((id) => entries[id]?.source !== 'original, this repository' || entries[id]?.license !== 'MIT'), 'ids whose source or license is not stated').toEqual([]);
  });

  test('is served as JSON, and the page can load it', async ({ request }) => {
    const res = await request.get('/ocurush/art/catalog.json');
    expect(res.status()).toBe(200);
    expect(res.headers()['content-type']).toMatch(/^application\/json/);
    expect(JSON.stringify(await res.json()) === JSON.stringify(readCatalog()), 'the served catalog is the file').toBe(true);
  });
});

test.describe('each picture is drawn', () => {
  async function expectDrawn(page, request, scope, id) {
    const item = ITEM_IDS.includes(id);
    const figure = page.locator(`${scope} ${FIGURE}[data-art="${id}"]`);
    const svg = figure.locator('svg[role="img"]');
    expect(await labeled(svg, id), `${id}: the aria-label is the catalog alt`).toBe(true);
    await expect(svg).toHaveAttribute('viewBox', item ? '0 0 96 96' : '0 0 480 300');
    await expect(figure.locator('p')).toHaveCount(0);
    expect(await figure.locator('text, image, use, foreignObject, script').count(), `${id}: forbidden elements`).toBe(0);
    expect(await figure.locator('[style], [href], [onload]').count(), `${id}: style, link or handler attributes`).toBe(0);
    const shapes = await svg.locator('rect, circle, ellipse, path, polygon').count();
    if (item) expect(shapes, `${id}: shapes`).toBeGreaterThanOrEqual(8);
    else expect(shapes, `${id}: shapes`).toBeGreaterThan(20);
    const tokens = [...new Set((await (await request.get('/ocurush/theme/tokens.css')).text()).match(/--color-[a-z0-9-]+(?=:)/g))];
    const stray = await figure.evaluate((el, names) => {
      const probe = document.createElement('div');
      document.body.append(probe);
      const palette = new Set(
        names.map((name) => {
          probe.style.setProperty('fill', `var(${name})`);
          return getComputedStyle(probe).fill;
        }),
      );
      probe.remove();
      const found = [];
      for (const shape of el.querySelectorAll('rect, circle, ellipse, path, polygon')) {
        const cs = getComputedStyle(shape);
        if ((cs.fill !== 'none' && !palette.has(cs.fill)) || (cs.stroke !== 'none' && !palette.has(cs.stroke))) found.push(shape.getAttribute('class') ?? '');
      }
      return found;
    }, tokens);
    expect(stray, `${id}: classes with a fill or stroke that is not a token`).toEqual([]);
    // the svg on the slot is the drawing of its id: the same elements, in order, each with exactly the attributes of its tree node
    // (geometry, transform, opacity and filter included), beside the label the art module adds to the root
    const wired = await page.evaluate(
      async ({ drawing, selector }) => {
        const tree = (await import(`/ocurush/art/${drawing}.js`)).default;
        const added = new Set(['role', 'aria-label', 'data-for']);
        const want = [];
        const walk = (n) => {
          want.push(`${n.tag} ${Object.entries(n.attrs).map(([k, v]) => `${k}=${v}`).sort().join(' ')}`);
          n.children.forEach(walk);
        };
        walk(tree);
        const have = [...document.querySelector(selector).querySelectorAll('svg, svg *')].map(
          (el) => `${el.localName} ${el.getAttributeNames().filter((k) => !added.has(k)).map((k) => `${k}=${el.getAttribute(k)}`).sort().join(' ')}`,
        );
        return want.length === have.length && want.every((v, i) => v === have[i]);
      },
      { drawing: id, selector: `${scope} ${FIGURE}[data-art="${id}"]` },
    );
    expect(wired, `${id}: the svg on its slot is its drawing, attributes included`).toBe(true);
  }

  for (const id of IDS) {
    test(`the scene art ${id} is an svg labeled with its alt text, painted with tokens only`, async ({ page, request }) => {
      const state = sceneWith(id);
      await open(page, { state: [state] });
      await expectDrawn(page, request, sceneKey(state), id);
    });
  }

  test('the day board shows packing-line', async ({ page, request }) => {
    await open(page, { state: ['state-outcome'] });
    await expectDrawn(page, request, '[data-key="board"]', 'packing-line');
  });

  test("the day board's baskets hold the candy cane, the gingerbread cookie and the chocolate Santa", async ({ page }) => {
    await open(page, { state: ['state-outcome'] });
    // a basket is a group with a direct handle path; its contents are its direct groups, each a product at least 12 CSS px tall
    const baskets = await page.locator(`[data-key="board"] ${FIGURE}[data-art="packing-line"] svg`).evaluate((svg) =>
      [...svg.querySelectorAll('g')]
        .filter((g) => g.querySelector(':scope > path.handle'))
        .map((g) => ({
          groups: [...g.children].filter((c) => c.localName === 'g').map((c) => ({ classes: ['cane', 'dough', 'choc'].filter((cls) => c.querySelector(`.${cls}`)), height: c.getBoundingClientRect().height })),
          circles: [...g.children].filter((c) => c.localName === 'circle').length,
        })),
    );
    expect(baskets.length, 'baskets on the board').toBeGreaterThanOrEqual(7);
    const wrong = baskets.flatMap((b, i) => (b.groups.length === 3 && b.circles === 0 && ['cane', 'dough', 'choc'].every((cls, k) => b.groups[k].classes.join() === cls) ? [] : [i]));
    expect(wrong, 'basket indexes that do not hold the three products in place of the filler').toEqual([]);
    const small = baskets.flatMap((b, i) => b.groups.flatMap((g, k) => (g.height >= 12 ? [] : [`${i}:${['cane', 'dough', 'choc'][k]}`])));
    expect(small, 'basket index and product class under 12 CSS px tall').toEqual([]);
  });

  test('the season result shows season-result', async ({ page, request }) => {
    await open(page, { state: ['state-season-end'] });
    await expectDrawn(page, request, '[data-key="result"]', 'season-result');
  });
});

test.describe('a picture that is not drawn', () => {
  test('shows its alt text in a framed placeholder, and an unknown id or no art shows nothing', async ({ page }) => {
    await routeUndrawn(page, ['late-truck-bay']);
    const state = sceneWith('late-truck-bay');
    await open(page, { state: [state] });
    const figure = page.locator(`${sceneKey(state)} ${FIGURE}`);
    await expect(figure.locator('p')).toBeVisible();
    expect((await figure.locator('p').textContent()) === ALT['late-truck-bay'], 'late-truck-bay: the placeholder holds the catalog alt').toBe(true);
    await expect(figure.locator('svg')).toHaveCount(0);
    const radius = await page.evaluate(() => {
      const probe = document.createElement('div');
      probe.style.setProperty('border-top-left-radius', getComputedStyle(document.documentElement).getPropertyValue('--radius-art').trim());
      document.body.append(probe);
      const value = getComputedStyle(probe).borderTopLeftRadius;
      probe.remove();
      return value;
    });
    expect(radius).not.toBe('0px');
    expect(await figure.evaluate((el) => getComputedStyle(el).borderTopLeftRadius)).toBe(radius);
  });

  test('a quiet poll leaves the placeholder as it is', async ({ page }) => {
    await routeUndrawn(page, ['late-truck-bay']);
    const serve = await open(page, { state: ['state-pending'] });
    await expect(page.locator(`${FIGURE} p`)).toBeVisible();
    await expect(page.locator(`${FIGURE} svg`)).toBeVisible();
    const mutations = await countMutations(page);
    const before = serve.count('state');
    await expect.poll(() => serve.count('state')).toBeGreaterThanOrEqual(before + 3);
    expect(await mutations()).toBe(0);
  });

  test('holds its whole alt text on a narrow screen', async ({ page }) => {
    await page.setViewportSize({ width: 320, height: 640 });
    // the id of the longest alt text in the catalog
    const id = Object.keys(ALT).reduce((a, b) => (ALT[b].length > ALT[a].length ? b : a));
    await routeUndrawn(page, [id]);
    const state = sceneWith(id);
    await open(page, { state: [state] });
    const note = page.locator(`${sceneKey(state)} ${FIGURE} p`);
    await expect(note).toBeVisible();
    const fits = await note.evaluate((el) => el.scrollHeight <= el.clientHeight && el.getBoundingClientRect().bottom <= el.parentElement.getBoundingClientRect().bottom + 1);
    expect(fits, `${id}: the placeholder text stays inside its frame`).toBe(true);
  });

  test('an id that is not in the catalog leaves its slot empty and hidden, and no art leaves no slot', async ({ page }) => {
    const unknown = sceneWith('no-such-picture');
    unknown.body.scenes[1].art = null;
    await open(page, { state: [unknown] });
    await expect(page.locator(`${sceneKey(unknown)} h2[data-key="kind"]`)).toBeVisible();
    // the art module has run once its module has been evaluated and the slot's mutation records are handled
    await page.evaluate(async () => {
      await import('/ocurush/js/art.js');
      await new Promise((resolve) => setTimeout(resolve, 0));
    });
    const slot = page.locator(`${sceneKey(unknown)} ${FIGURE}`);
    await expect(slot).toHaveCount(1);
    expect(await slot.evaluate((el) => el.childNodes.length)).toBe(0);
    await expect(slot).toBeHidden();
    await expect(page.locator(`[data-key="scene:${unknown.body.scenes[1].id}"] ${FIGURE}`)).toHaveCount(0);
  });

  test('a failed scene shows no picture, though its state names an art id', async ({ page }) => {
    const state = fixture('state-scene-failed');
    const failed = state.scenes.filter((s) => s.status === 'failed' && typeof s.art === 'string' && ALT[s.art]);
    expect(failed.length, 'failed scenes of the fixture that name a catalog id').toBeGreaterThan(0);
    await open(page, { state: [{ status: 200, body: state }] });
    for (const s of failed) {
      await expect(page.locator(`[data-key="scene:${s.id}"] [data-key="failed"]`)).toBeVisible();
      await expect(page.locator(`[data-key="scene:${s.id}"] ${FIGURE}`), `${s.id}: a picture slot`).toHaveCount(0);
    }
  });
});

test.describe('no scene renders without its picture or its alt text', () => {
  // the fixture states that show scenes
  const SCENE_STATES = ['state-scenes', 'state-pending', 'state-not-in-time', 'state-scene-failed', 'state-outcome', 'state-outcome-no-board', 'state-season-end', 'state-season-end-no-result'];

  // Opens each state; expects the page to show exactly its scenes, a slot in each one that has not failed, and, for each of those, the
  // slot to hold its fixture art id and shownWithAlt to hold. Returns the number of scenes checked, at least 14.
  async function checkStates(page, undrawn) {
    let checked = 0;
    for (const name of SCENE_STATES) {
      const state = fixture(name);
      const serve = await open(page, { state: [name] });
      const live = state.scenes.filter((s) => s.status !== 'failed');
      await expect(page.locator('#game section[data-key^="scene:"]'), `${name}: the scenes shown`).toHaveCount(state.scenes.length);
      await expect(page.locator(`#game section[data-key^="scene:"]:has(${FIGURE})`), `${name}: the scenes shown with a slot`).toHaveCount(live.length);
      for (const scene of live) {
        const scope = `[data-key="scene:${scene.id}"]`;
        await expect(page.locator(`${scope} h2[data-key="kind"]`), `${name}: the scene ${scene.id}`).toBeVisible();
        await expect(page.locator(`${scope} ${FIGURE}[data-art="${scene.art}"]`), `${name}: ${scene.id} has a slot of its art id`).toHaveCount(1);
        const id = scene.art;
        if (undrawn) await expect(page.locator(`${scope} ${FIGURE} p`), `${name}: ${scene.id} shows a placeholder`).toHaveCount(1);
        else await expect(page.locator(`${scope} ${FIGURE} svg[role="img"]`), `${name}: ${scene.id} shows its picture`).toHaveCount(1);
        expect(await shownWithAlt(page, scope, id), `${name}: ${scene.id} shows its picture or its alt text`).toBe(true);
        checked += 1;
      }
      await page.goto('about:blank');
      await serve.dispose();
    }
    expect(checked, 'non-failed scenes checked').toBeGreaterThanOrEqual(14);
    return checked;
  }

  test('every non-failed scene of the fixture states shows its picture and its alt text', async ({ page }) => {
    const expected = SCENE_STATES.reduce((n, name) => n + fixture(name).scenes.filter((s) => s.status !== 'failed').length, 0);
    expect(await checkStates(page, false), 'scenes checked').toBe(expected);
  });

  test('every non-failed scene of the fixture states shows its alt text when none of the pictures is drawn', async ({ page }) => {
    await routeUndrawn(page, IDS);
    const expected = SCENE_STATES.reduce((n, name) => n + fixture(name).scenes.filter((s) => s.status !== 'failed').length, 0);
    expect(await checkStates(page, true), 'scenes checked').toBe(expected);
  });

  test('every scene file of the content names an art id of the catalog', () => {
    const root = path.join(REPO, 'content');
    const files = fs
      .readdirSync(root)
      .filter((name) => fs.statSync(path.join(root, name)).isDirectory())
      .flatMap((name) => {
        const dir = path.join(root, name, 'scenes');
        return fs.existsSync(dir) ? fs.readdirSync(dir).filter((f) => f.endsWith('.json')).map((f) => path.join(dir, f)) : [];
      });
    expect(files.length, 'scene files checked').toBeGreaterThanOrEqual(4);
    // a file that does not parse as a JSON object names no art id (only its name is reported, never its text)
    const artOf = (file) => {
      try {
        return JSON.parse(fs.readFileSync(file, 'utf8'))?.art;
      } catch {
        return undefined;
      }
    };
    const missing = files.filter((file) => {
      const art = artOf(file);
      return typeof art !== 'string' || !Object.hasOwn(ALT, art);
    });
    // every season's scene files, rush-week's included, name an id of web/art/catalog.json: an existing one, or a new id added to
    // content/art-ids.json and the catalog with its drawing
    expect(missing.map((file) => path.relative(REPO, file)), 'scene files whose art is not a catalog id').toEqual([]);
  });
});

test.describe('the kit parts shared with the item pictures', () => {
  // The tree a drawing module exports, read in Node: the test runner may hand back the module namespace as the default export of a
  // wrapper, so the tree is the innermost default.
  async function treeOf(id) {
    let module = await import(pathToFileURL(path.join(REPO, 'web', 'art', `${id}.js`)).href);
    while (module.default?.default !== undefined) module = module.default;
    return module.default;
  }

  // The packing-line and season-result trees, each pinned by its JSON length and sha-256: the packing-line with the three products in
  // its baskets (Story 4.5b), the season-result as it was before the item pictures. Any change to either tree turns this red, a redraw
  // or a change to any kit part either picture uses; a story that makes such a change on purpose updates the line of each tree it
  // changes.
  const EARLIER = {
    'packing-line': [39858, '0278d6f4895f7239da0d5809aae8a1ca968a3fa438909c6237ba7f2375d62efe'],
    'season-result': [13115, '3a23ea56205e2c3aafee3ccb5114543c5c8e0c61e62832e8c373e7d858b28aad'],
  };

  test('the packing-line and season-result trees are the trees pinned for them', async () => {
    const changed = [];
    for (const [id, [length, digest]] of Object.entries(EARLIER)) {
      const tree = JSON.stringify(await treeOf(id));
      if (tree.length !== length || crypto.createHash('sha256').update(tree).digest('hex') !== digest) changed.push(id);
    }
    expect(changed, 'pictures whose tree changed').toEqual([]);
  });

  // The chocolate Santa badge as it was before the figure moved into the kit (Story 4.5b): its tree's JSON length and sha-256. Any change
  // to the badge or to the kit's chocolateSanta part turns this red; a story that makes such a change on purpose updates this line.
  const BADGE = [2008, '6f02bc9de8d99824522fc59040fa9839f862a9ae943e12d5f86ad5e67543004a'];
  const IDENTITY = 'translate(48 48) scale(1) translate(-48 -48)';

  test('the chocolate Santa badge draws the same shapes through the kit part as it did before', async () => {
    const tree = await treeOf('chocolate-santa');
    // the kit part's wrapper group is the identity transform and carries no other attribute: it is lifted out, and what is left is the
    // badge's own tree
    const wrappers = tree.children.filter((c) => c.tag === 'g' && JSON.stringify(c.attrs) === JSON.stringify({ transform: IDENTITY }));
    expect(wrappers.length, 'identity wrapper groups in the badge').toBe(1);
    const lifted = JSON.stringify({ ...tree, children: tree.children.flatMap((c) => (wrappers.includes(c) ? c.children : [c])) });
    expect([lifted.length, crypto.createHash('sha256').update(lifted).digest('hex')], 'length and digest of the badge shapes').toEqual(BADGE);
  });

  test('the gift basket holds the candy cane, the gingerbread cookie and the wrapped box, not the default contents', async () => {
    const classes = new Set();
    const walk = (n) => {
      classes.add(n.attrs.class);
      n.children.forEach(walk);
    };
    walk(await treeOf('gift-basket'));
    expect(['cane', 'dough', 'box'].filter((cls) => !classes.has(cls)), 'parts the gift basket lacks').toEqual([]);
    expect(classes.has('snow-cap'), 'the gift basket holds the default snowy cookie').toBe(false);
  });
});

test.describe('a picture on a slot', () => {
  test('stays the same node, and is not drawn again, when the state changes around it', async ({ page }) => {
    // the second state is held until the first state's picture is marked, so the mark is always made before the change
    const gate = hold();
    await open(page, { state: ['state-pending', { file: 'state-outcome', until: gate.until }] });
    const scene = '[data-key="scene:OCR-2-D2-expiry-1"]';
    const svg = page.locator(`${scene} ${FIGURE} svg`);
    await expect(svg).toHaveCount(1);
    await expect(page.locator('[data-key="board"]')).toHaveCount(0);
    await svg.evaluate((el) => {
      el.__mine = true;
    });
    gate.release();
    // the second state adds the day board (and its picture) around the same scene
    await expect(page.locator(`[data-key="board"] ${FIGURE}[data-art="packing-line"] svg`)).toHaveCount(1, { timeout: 20000 });
    await expect(svg).toHaveCount(1);
    expect(await svg.evaluate((el) => el.__mine === true), 'the svg on the scene slot is the node that was first drawn').toBe(true);
  });
});

test.describe('a drawing is built through the allowlist', () => {
  test('a tag, attribute, filter or depth that is not allowed is left out, and the allowed parts are drawn', async ({ page }) => {
    const module = `
      const leaf = (tag, attrs) => ({ tag, attrs, children: [] });
      let deep = leaf('rect', { class: 'deep', x: 0, y: 0, width: 4, height: 4 });
      for (let i = 0; i < 14; i++) deep = { tag: 'g', attrs: {}, children: [deep] };
      export default {
        tag: 'svg',
        attrs: { viewBox: '0 0 480 300', onload: 'x', style: 'color: red', href: 'x' },
        children: [
          leaf('rect', { class: 'wall', x: 0, y: 0, width: 10, height: 10, filter: 'url(#shade)', onclick: 'x' }),
          leaf('rect', { class: 'door', x: 0, y: 0, width: 10, height: 10, filter: 'url(http://x/)' }),
          leaf('script', {}),
          leaf('foreignObject', {}),
          leaf('image', { href: 'x' }),
          { tag: 'g', attrs: {}, children: [leaf('circle', { class: 'star', cx: 5, cy: 5, r: 2 })] },
          deep,
        ],
      };`;
    await page.route('**/ocurush/art/late-truck-bay.js', (route) => route.fulfill({ status: 200, contentType: 'text/javascript', body: module }));
    const state = sceneWith('late-truck-bay');
    await open(page, { state: [state] });
    const svg = page.locator(`${sceneKey(state)} ${FIGURE} svg`);
    await expect(svg).toHaveCount(1);
    await expect(svg.locator('circle.star')).toHaveCount(1);
    await expect(svg.locator('rect.wall')).toHaveAttribute('filter', 'url(#shade)');
    await expect(svg.locator('rect.door')).not.toHaveAttribute('filter', /.*/);
    expect(await svg.locator('script, foreignObject, image, rect.deep').count(), 'tags or depth that are not allowed').toBe(0);
    expect(await svg.evaluate((el) => [el, ...el.querySelectorAll('*')].filter((n) => n.hasAttribute('onload') || n.hasAttribute('onclick') || n.hasAttribute('style') || n.hasAttribute('href')).length), 'attributes that are not allowed').toBe(0);
  });
});

test.describe('the game plays when the art fails (live)', () => {
  test.beforeEach(() => clearSeat());
  test.afterEach(() => clearSeat());

  const cases = [
    ['the art module is not found', '**/ocurush/js/art.js', 404],
    ['the catalog answers 500', '**/ocurush/art/catalog.json', 500],
    ['one drawing is not found', '**/ocurush/art/damp-dock-door.js', 404],
    ['one drawing throws when it loads', '**/ocurush/art/packing-line.js', 200, 'throw new Error("drawing failed");'],
  ];
  for (const [title, pattern, status, body = ''] of cases) {
    test(`${title}: no picture is shown, and a scene is played to its outcome and the next day`, async ({ page }) => {
      await page.route(pattern, (route) => route.fulfill({ status, body, contentType: body === '' ? undefined : 'text/javascript' }));
      await openOnScene(page);
      await expect(page.locator(`#game ${FIGURE}`).first()).toBeAttached();
      await expect(page.locator(`#game ${FIGURE}:visible`)).toHaveCount(0);
      await playScenes(page);
      await advanceDay(page);
      await expect(page.locator(`#game ${FIGURE}:visible`)).toHaveCount(0);
      expect(await page.locator('#game figure svg, #game figure p').count()).toBe(0);
    });
  }
});

test.describe('motion allowed', () => {
  test.use({ reducedMotion: 'no-preference' });

  test('a new picture fades in over the scene duration, and a quiet poll changes nothing', async ({ page }) => {
    const serve = await open(page, { state: ['state-pending'] });
    const svg = page.locator(`${FIGURE} svg`).first();
    await expect(svg).toBeVisible();
    const seen = await svg.evaluate((el) => {
      const cs = getComputedStyle(el);
      return { name: cs.animationName, duration: cs.animationDuration, running: el.getAnimations().some((a) => a.animationName === 'scene-in') };
    });
    expect(seen.name).toBe('scene-in');
    expect(seen.duration).toBe('0.25s');
    expect(seen.running).toBe(true);
    const mutations = await countMutations(page);
    const before = serve.count('state');
    await expect.poll(() => serve.count('state')).toBeGreaterThanOrEqual(before + 3);
    expect(await mutations()).toBe(0);
  });

  test('the placeholder does not fade', async ({ page }) => {
    await routeUndrawn(page, ['late-truck-bay']);
    const state = sceneWith('late-truck-bay');
    await open(page, { state: [state] });
    const note = page.locator(`${sceneKey(state)} ${FIGURE} p`);
    await expect(note).toBeVisible();
    expect(await note.evaluate((el) => getComputedStyle(el).animationName)).toBe('none');
  });
});

test.describe('reduced motion', () => {
  test.use({ reducedMotion: 'reduce' });

  test('a new picture appears with no animation', async ({ page }) => {
    await open(page, { state: ['state-pending'] });
    const svg = page.locator(`${FIGURE} svg`).first();
    await expect(svg).toBeVisible();
    expect(await svg.evaluate((el) => getComputedStyle(el).animationName)).toBe('none');
    expect(await page.evaluate(() => document.getAnimations().length)).toBe(0);
  });
});

test.describe('a live season', () => {
  test.beforeEach(() => clearSeat());
  test.afterEach(() => clearSeat());

  test('each real scene, each settled day board and the result show their pictures', async ({ page }) => {
    test.setTimeout(120000);
    const answers = [];
    page.on('response', async (res) => {
      if (res.request().method() !== 'GET' || new URL(res.url()).pathname !== '/ocurush/api/state') return;
      try {
        answers.push(await res.json());
      } catch {
        // an answer without a JSON body is not recorded
      }
    });
    const latest = (pred) => answers.findLast((a) => a && a.game && pred(a));
    const expectPicture = async (scope, id) => {
      expect(await labeled(page.locator(`${scope} ${FIGURE}[data-art="${id}"] svg[role="img"]`), id), `${scope}: the ${id} picture with its catalog alt`).toBe(true);
    };
    // true when the drawing module of <id> answers a picture tree, as art.js decides between the picture and the placeholder
    const drawn = (id) => page.evaluate(async (name) => (await import(`/ocurush/art/${name}.js`)).default?.tag === 'svg', id);

    await page.goto('/ocurush/');
    await expect(page.locator(NEXT_DAY)).toBeVisible();
    const started = page.waitForResponse((r) => r.request().method() === 'POST' && new URL(r.url()).pathname === '/ocurush/api/game');
    await page.locator('#new-game').click();
    expect((await started).status()).toBe(200);
    await expect(page.locator('[data-key="line:day-zero"]')).toBeVisible();

    let keyPictures = 0;
    let days = 0;
    for (;;) {
      await advanceDay(page);
      days += 1;
      await expect.poll(() => latest((a) => a.game.day === days && a.game.phase === 'scenes') !== undefined, { timeout: 30000 }).toBe(true);
      await expect(page.locator(ENABLED).first()).toBeVisible({ timeout: 30000 });

      // every real scene of the day that has not failed names a catalog id and shows its picture, or its alt text when the id has no
      // drawing (a failed scene has no slot)
      const scenes = latest((a) => a.game.day === days && a.game.phase === 'scenes').scenes;
      for (const scene of scenes) {
        if (scene.status === 'failed') continue;
        expect(typeof scene.art === 'string' && Object.hasOwn(ALT, scene.art), `${scene.id}: the scene names a catalog art id`).toBe(true);
        const scope = `[data-key="scene:${scene.id}"]`;
        const shown = (await drawn(scene.art)) ? 'svg[role="img"]' : 'p';
        await expect(page.locator(`${scope} ${FIGURE} > ${shown}`), `${scene.id}: the scene shows its picture when its id is drawn`).toHaveCount(1);
        expect(await shownWithAlt(page, scope, scene.art), `${scene.id}: the scene shows its picture or its alt text`).toBe(true);
        keyPictures += 1;
      }

      await playScenes(page);

      // each settled day's board shows its picture
      await expect.poll(() => latest((a) => a.game.day === days && a.board !== null && a.game.phase !== 'scenes') !== undefined, { timeout: 30000 }).toBe(true);
      await expectPicture('[data-key="board"]', 'packing-line');
      if (latest((a) => a.game.day === days && a.board !== null && a.game.phase !== 'scenes').game.phase === 'seasonEnd') break;
      expect(days).toBeLessThan(10);
    }
    await expect.poll(() => latest((a) => a.game.phase === 'seasonEnd' && a.result !== null) !== undefined, { timeout: 30000 }).toBe(true);
    await expectPicture('[data-key="result"]', 'season-result');
    expect(keyPictures, 'key scene pictures seen').toBeGreaterThanOrEqual(1);
  });
});

test.describe('the focused control', () => {
  test('stays in view when a new day draws its scene picture above the first option', async ({ page }) => {
    const serve = await open(page, { state: ['state-raising'] });
    await expect(page.locator('[data-key="line:raising"]')).toBeVisible();
    serve.set('state', ['state-scenes']);
    const first = page.locator(ENABLED).first();
    await expect(first).toBeFocused();
    await expect(page.locator(`${FIGURE} svg`).first()).toBeVisible();
    await expect(first).toBeInViewport({ ratio: 1 });
  });

  test('stays in view when an outcome draws the board picture above Next day', async ({ page }) => {
    await open(page, { state: ['state-pending', 'state-outcome'] });
    await expect(page.locator(`[data-key="board"] ${FIGURE} svg`)).toHaveCount(1);
    const nextDay = page.locator(NEXT_DAY);
    await expect(nextDay).toBeFocused();
    await expect(nextDay).toBeInViewport({ ratio: 1 });
  });
});
