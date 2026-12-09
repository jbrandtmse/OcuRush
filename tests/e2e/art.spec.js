// Story 4.4, the art catalog and the key pictures: the catalog lists exactly the art ids of the content and is served as JSON, each
// picture is drawn on its slot with its alt text and token paint only, an undrawn id shows its alt in a framed placeholder, the game
// plays when any part of the art fails, a new picture fades in over --motion-scene (none under reduced motion) and a quiet poll
// changes nothing, and a live season shows each real scene, board and result with its picture. Failure messages hold ids, keys and
// counts only, never a page text.
import fs from 'node:fs';
import path from 'node:path';
import { test, expect, serveFixtures, fixture, openOnScene } from './support.js';
import { clearSeat } from '../contract/stack.js';

const REPO = path.join(import.meta.dirname, '..', '..');
const CATALOG_FILE = path.join(REPO, 'web', 'art', 'catalog.json');
const readCatalog = () => JSON.parse(fs.readFileSync(CATALOG_FILE, 'utf8'));
const IDS = JSON.parse(fs.readFileSync(path.join(REPO, 'content', 'art-ids.json'), 'utf8'));
const ALT = Object.fromEntries(readCatalog().map((e) => [e.id, e.alt]));
const SCENE_IDS = IDS.filter((id) => id !== 'packing-line' && id !== 'season-result');
const LICENSES = ['MIT', 'BSD-2-Clause', 'BSD-3-Clause', 'Apache-2.0', 'ISC', '0BSD'];
const FIGURE = 'figure[data-key="art"]';

async function open(page, plan) {
  const serve = await serveFixtures(page, plan);
  await page.goto('/ocurush/');
  return serve;
}

// The fixture state-scenes with its first scene's art id set to <id> (null for none).
function sceneWith(id) {
  const state = fixture('state-scenes');
  state.scenes[0].art = id;
  return { status: 200, body: state };
}

const sceneKey = (state) => `[data-key="scene:${state.body.scenes[0].id}"]`;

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

  test('is served as JSON, and the page can load it', async ({ request }) => {
    const res = await request.get('/ocurush/art/catalog.json');
    expect(res.status()).toBe(200);
    expect(res.headers()['content-type']).toMatch(/^application\/json/);
    expect(await res.json()).toEqual(readCatalog());
  });
});

test.describe('each picture is drawn', () => {
  async function expectDrawn(page, request, scope, id) {
    const figure = page.locator(`${scope} ${FIGURE}[data-art="${id}"]`);
    const svg = figure.locator('svg[role="img"]');
    await expect(svg).toHaveCount(1);
    await expect(svg).toHaveAttribute('aria-label', ALT[id]);
    await expect(svg).toHaveAttribute('viewBox', '0 0 480 300');
    await expect(figure.locator('p')).toHaveCount(0);
    expect(await figure.locator('text, image, use, foreignObject, script').count(), `${id}: forbidden elements`).toBe(0);
    expect(await figure.locator('[style], [href], [onload]').count(), `${id}: style, link or handler attributes`).toBe(0);
    expect(await svg.locator('rect, circle, ellipse, path, polygon').count(), `${id}: shapes`).toBeGreaterThan(20);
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
    // the svg on the slot is the drawing of its id: the same elements with the same classes as the module's tree
    const wired = await page.evaluate(
      async ({ drawing, selector }) => {
        const tree = (await import(`/ocurush/art/${drawing}.js`)).default;
        const want = [];
        const walk = (n) => {
          want.push(`${n.tag}.${n.attrs.class ?? ''}`);
          n.children.forEach(walk);
        };
        walk(tree);
        const have = [...document.querySelector(selector).querySelectorAll('svg, svg *')].map((el) => `${el.localName}.${el.getAttribute('class') ?? ''}`);
        return want.length === have.length && want.every((v, i) => v === have[i]);
      },
      { drawing: id, selector: `${scope} ${FIGURE}[data-art="${id}"]` },
    );
    expect(wired, `${id}: the svg on its slot is not its drawing`).toBe(true);
  }

  for (const id of SCENE_IDS) {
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

  test('the season result shows season-result', async ({ page, request }) => {
    await open(page, { state: ['state-season-end'] });
    await expectDrawn(page, request, '[data-key="result"]', 'season-result');
  });
});

test.describe('a picture that is not drawn', () => {
  test('shows its alt text in a framed placeholder, and an unknown id or no art shows nothing', async ({ page }) => {
    await page.route('**/ocurush/art/late-truck-bay.js', (route) => route.fulfill({ status: 200, contentType: 'text/javascript', body: 'export default null;' }));
    const state = sceneWith('late-truck-bay');
    await open(page, { state: [state] });
    const figure = page.locator(`${sceneKey(state)} ${FIGURE}`);
    await expect(figure.locator('p')).toHaveText(ALT['late-truck-bay']);
    await expect(figure.locator('p')).toBeVisible();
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
    await page.route('**/ocurush/art/late-truck-bay.js', (route) => route.fulfill({ status: 200, contentType: 'text/javascript', body: 'export default null;' }));
    const serve = await open(page, { state: ['state-pending'] });
    await expect(page.locator(`${FIGURE} p`)).toBeVisible();
    await expect(page.locator(`${FIGURE} svg`)).toBeVisible();
    await page.evaluate(() => {
      window.__mutations = 0;
      new MutationObserver((list) => {
        window.__mutations += list.length;
      }).observe(document.body, { subtree: true, childList: true, attributes: true, characterData: true });
    });
    const before = serve.count('state');
    await expect.poll(() => serve.count('state')).toBeGreaterThanOrEqual(before + 3);
    expect(await page.evaluate(() => window.__mutations)).toBe(0);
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

  // Plays the day's scenes to their outcomes and goes on with Next day.
  async function playADay(page) {
    const enabled = page.locator('#game button[data-option]:not([aria-disabled="true"])');
    for (let i = 0; i < 10 && (await enabled.count()) > 0; i++) {
      const first = enabled.first();
      const scene = await first.getAttribute('data-scene');
      await first.click();
      await expect(page.locator(`[data-key="scene:${scene}"] [data-key="outcome"]`)).toBeVisible({ timeout: 30000 });
    }
    const nextDay = page.locator('#game button[data-key="next-day"]');
    await expect(nextDay).toBeVisible({ timeout: 30000 });
    for (let tries = 0; tries < 10; tries++) {
      const advanced = page.waitForResponse((r) => r.request().method() === 'POST' && new URL(r.url()).pathname === '/ocurush/api/day/advance');
      await nextDay.click();
      const answer = await advanced;
      if (answer.status() !== 409 || (await answer.json().catch(() => null))?.error?.code !== 'busy') {
        expect(answer.status()).toBe(200);
        return;
      }
      await new Promise((resolve) => setTimeout(resolve, 1000));
    }
    throw new Error('Next day was always answered busy');
  }

  const cases = [
    ['the art module is not found', '**/ocurush/js/art.js', 404],
    ['the catalog answers 500', '**/ocurush/art/catalog.json', 500],
    ['one drawing is not found', '**/ocurush/art/damp-dock-door.js', 404],
  ];
  for (const [title, pattern, status] of cases) {
    test(`${title}: no picture is shown, and a scene is played to its outcome and the next day`, async ({ page }) => {
      await page.route(pattern, (route) => route.fulfill({ status, body: '' }));
      await openOnScene(page);
      await expect(page.locator(`#game ${FIGURE}`).first()).toBeAttached();
      await expect(page.locator(`#game ${FIGURE}:visible`)).toHaveCount(0);
      await playADay(page);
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
    await page.evaluate(() => {
      window.__mutations = 0;
      new MutationObserver((list) => {
        window.__mutations += list.length;
      }).observe(document.body, { subtree: true, childList: true, attributes: true, characterData: true });
    });
    const before = serve.count('state');
    await expect.poll(() => serve.count('state')).toBeGreaterThanOrEqual(before + 3);
    expect(await page.evaluate(() => window.__mutations)).toBe(0);
  });

  test('the placeholder does not fade', async ({ page }) => {
    await page.route('**/ocurush/art/late-truck-bay.js', (route) => route.fulfill({ status: 200, contentType: 'text/javascript', body: 'export default null;' }));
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
    const nextDay = page.locator('#game button[data-key="next-day"]');
    const enabled = page.locator('#game button[data-option]:not([aria-disabled="true"])');
    const expectPicture = async (scope, id) => {
      await expect(page.locator(`${scope} ${FIGURE}[data-art="${id}"] svg[role="img"]`)).toHaveAttribute('aria-label', ALT[id]);
    };

    await page.goto('/ocurush/');
    await expect(nextDay).toBeVisible();
    const started = page.waitForResponse((r) => r.request().method() === 'POST' && new URL(r.url()).pathname === '/ocurush/api/game');
    await page.locator('#new-game').click();
    expect((await started).status()).toBe(200);
    await expect(page.locator('[data-key="line:day-zero"]')).toBeVisible();

    let keyPictures = 0;
    let boards = 0;
    let days = 0;
    for (;;) {
      let answer = null;
      for (let tries = 0; tries < 10; tries++) {
        const advanced = page.waitForResponse((r) => r.request().method() === 'POST' && new URL(r.url()).pathname === '/ocurush/api/day/advance');
        await nextDay.click();
        answer = await advanced;
        if (answer.status() !== 409 || (await answer.json().catch(() => null))?.error?.code !== 'busy') break;
        await new Promise((resolve) => setTimeout(resolve, 1000));
      }
      expect(answer.status()).toBe(200);
      days += 1;
      await expect.poll(() => latest((a) => a.game.day === days && a.game.phase === 'scenes') !== undefined, { timeout: 30000 }).toBe(true);
      await expect(enabled.first()).toBeVisible({ timeout: 30000 });

      // every real scene of the day that names a catalog id shows that drawing
      const scenes = latest((a) => a.game.day === days && a.game.phase === 'scenes').scenes;
      for (const scene of scenes) {
        if (typeof scene.art !== 'string' || !ALT[scene.art]) continue;
        await expectPicture(`[data-key="scene:${scene.id}"]`, scene.art);
        keyPictures += 1;
      }

      for (let i = 0; i < 10 && (await enabled.count()) > 0; i++) {
        const first = enabled.first();
        const scene = await first.getAttribute('data-scene');
        await first.click();
        await expect(page.locator(`[data-key="scene:${scene}"] [data-key="outcome"]`)).toBeVisible({ timeout: 30000 });
      }

      await expect.poll(() => latest((a) => a.game.day === days && a.board !== null && a.game.phase !== 'scenes') !== undefined, { timeout: 30000 }).toBe(true);
      await expectPicture('[data-key="board"]', 'packing-line');
      boards += 1;
      if (latest((a) => a.game.day === days && a.board !== null && a.game.phase !== 'scenes').game.phase === 'seasonEnd') break;
      expect(days).toBeLessThan(10);
    }
    await expect.poll(() => latest((a) => a.game.phase === 'seasonEnd' && a.result !== null) !== undefined, { timeout: 30000 }).toBe(true);
    await expectPicture('[data-key="result"]', 'season-result');
    expect(keyPictures, 'key scene pictures seen').toBeGreaterThanOrEqual(1);
    expect(boards, 'day boards with a picture').toBe(days);
  });
});
