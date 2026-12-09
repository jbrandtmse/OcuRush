// Story 4.3, the holiday frame, on fixtures (no live game): the tokens apply, the frame and the snow canvas are decorative, text meets
// WCAG AA on every fixture state, focus shows the warm ring, and the page never scrolls sideways. Failure messages hold counts, keys and
// ratios only, never a page text.
import { test, expect, serveFixtures, R1 } from './support.js';

async function open(page, plan) {
  const serve = await serveFixtures(page, plan);
  await page.goto('/ocurush/');
  return serve;
}

// The value of <token> as the CSS property <prop> computes it (a color becomes rgb(...)), through a probe element.
async function resolved(page, prop, token) {
  return page.evaluate(
    ([p, t]) => {
      const raw = getComputedStyle(document.documentElement).getPropertyValue(t).trim();
      if (raw === '') return null;
      const probe = document.createElement('div');
      probe.style.setProperty(p, raw);
      document.body.append(probe);
      const value = getComputedStyle(probe).getPropertyValue(p);
      probe.remove();
      return value;
    },
    [prop, token],
  );
}

test.describe('the tokens apply', () => {
  test('the page ground, the type, the scene wall, a choice card and the board figures come from the tokens', async ({ page }) => {
    await open(page, { state: ['state-scenes'] });
    await expect(page.locator('#game button[data-option]').first()).toBeVisible();
    const navy = await resolved(page, 'background-color', '--color-navy');
    const wall = await resolved(page, 'background-color', '--color-wall');
    const paper = await resolved(page, 'background-color', '--color-paper');
    const ink = await resolved(page, 'color', '--color-text-on-paper');
    const sans = await resolved(page, 'font-family', '--font-sans');
    for (const value of [navy, wall, paper, ink, sans]) expect(value).toBeTruthy();
    const read = (selector) =>
      page.locator(selector).first().evaluate((el) => {
        const cs = getComputedStyle(el);
        return { bg: cs.backgroundColor, color: cs.color, family: cs.fontFamily, numeric: cs.fontVariantNumeric };
      });
    expect((await read('body')).bg).toBe(navy);
    expect((await read('body')).family).toBe(sans);
    expect((await read('#game section[data-key^="scene:"]')).bg).toBe(wall);
    const option = await read('#game button[data-option]');
    expect(option.bg).toBe(paper);
    expect(option.color).toBe(ink);
  });

  test('the board figures use tabular numerals', async ({ page }) => {
    await open(page, { state: ['state-outcome'] });
    await expect(page.locator('#game [data-key="board"] dd').first()).toBeVisible();
    const numerics = await page.locator('#game [data-key="board"] dd').evaluateAll((all) => all.map((el) => getComputedStyle(el).fontVariantNumeric));
    expect(numerics.length).toBeGreaterThan(0);
    expect(numerics.filter((n) => !n.includes('tabular-nums'))).toEqual([]);
  });

  test('the three stylesheets are served as CSS from /ocurush/theme/', async ({ request }) => {
    for (const name of ['tokens', 'frame', 'motion']) {
      const res = await request.get(`/ocurush/theme/${name}.css`);
      expect(res.status()).toBe(200);
      expect(res.headers()['content-type']).toContain('text/css');
    }
  });
});

test.describe('without script', () => {
  test.use({ javaScriptEnabled: false });

  test('the page is styled and shows its noscript line, and nothing moves', async ({ page }) => {
    await page.goto('/ocurush/');
    await expect(page.locator('noscript p')).toBeVisible();
    await expect(page.locator('#frame')).toBeVisible();
    await expect(page.locator('body')).toHaveCSS('background-color', 'rgb(17, 44, 68)');
    await expect(page.locator('html')).not.toHaveAttribute('data-motion', /.*/);
    await expect(page.locator('noscript p')).toHaveCSS('background-color', 'rgb(12, 32, 52)');
  });
});

test.describe('the frame', () => {
  test('the scenery and the snow canvas are visible, hidden from assistive technology and hold no text, and every shape is drawn in a token color', async ({
    page,
    request,
  }) => {
    await open(page, { state: ['state-scenes'] });
    await expect(page.locator('#game button[data-option]').first()).toBeVisible();
    for (const id of ['frame', 'snow']) {
      const el = page.locator(`#${id}`);
      await expect(el).toBeVisible();
      await expect(el).toHaveAttribute('aria-hidden', 'true');
      expect(await el.evaluate((n) => n.textContent)).toBe('');
    }
    for (const part of ['sky', 'ground', 'trees', 'warehouse', 'bay', 'lights']) {
      expect(await page.locator(`#frame [data-part="${part}"]`).count(), part).toBe(1);
    }
    expect(await page.locator('#frame .bulb').count()).toBeGreaterThanOrEqual(5);

    // every color token of tokens.css, as rgb()
    const css = await (await request.get('/ocurush/theme/tokens.css')).text();
    const names = [...new Set(css.match(/--color-[a-z0-9-]+(?=:)/g))];
    expect(names.length).toBeGreaterThan(20);
    const palette = new Set();
    for (const name of names) palette.add(await resolved(page, 'fill', name));
    const fills = await page.locator('#frame circle, #frame path, #frame rect, #frame ellipse').evaluateAll((all) =>
      all.filter((el) => !el.closest('defs')).map((el) => [el.getAttribute('class') ?? '', getComputedStyle(el).fill]),
    );
    expect(fills.length).toBeGreaterThan(50);
    const stray = fills.filter(([, fill]) => fill !== 'none' && !palette.has(fill));
    expect(stray.map(([klass]) => klass)).toEqual([]);
    const bulbFills = await page.locator('#frame .bulb').evaluateAll((all) => all.map((el) => getComputedStyle(el).fill));
    expect(bulbFills.filter((fill) => !palette.has(fill))).toEqual([]);
  });

  test('the frame has no inline style, no image and no text of its own', async ({ page }) => {
    await open(page, { state: ['state-scenes'] });
    await expect(page.locator('#game button[data-option]').first()).toBeVisible();
    const counts = await page.evaluate(() => ({
      styled: document.querySelectorAll('#frame [style], #snow[style]').length,
      images: document.querySelectorAll('#frame img, #frame image, #frame foreignObject, #frame text').length,
      links: document.querySelectorAll('link[rel="stylesheet"]:not([href^="/ocurush/"])').length,
    }));
    expect(counts).toEqual({ styled: 0, images: 0, links: 0 });
  });
});

// The WCAG AA check of every visible element with text of its own. Returns { checked, failures: [[key, ratio-or-reason]] }.
function contrastReport() {
  const parse = (value) => {
    const m = /^rgba?\(([^)]+)\)$/.exec(value);
    if (!m) return null;
    const p = m[1].split(/[\s,/]+/).filter(Boolean).map(Number);
    return { r: p[0], g: p[1], b: p[2], a: p.length > 3 ? p[3] : 1 };
  };
  const lum = ({ r, g, b }) => {
    const f = (v) => {
      const s = v / 255;
      return s <= 0.03928 ? s / 12.92 : ((s + 0.055) / 1.055) ** 2.4;
    };
    return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b);
  };
  const failures = [];
  let checked = 0;
  for (const el of document.querySelectorAll('body *')) {
    if (el.closest('svg, canvas, noscript, script, style')) continue;
    const own = Array.from(el.childNodes).some((n) => n.nodeType === 3 && n.textContent.trim() !== '');
    if (!own) continue;
    const cs = getComputedStyle(el);
    if (cs.visibility !== 'visible' || el.getClientRects().length === 0) continue;
    const key = el.getAttribute('data-key') ?? el.tagName.toLowerCase() + (el.id ? `#${el.id}` : '');
    const fg = parse(cs.color);
    if (!fg || fg.a < 1) {
      failures.push([key, 'text color alpha']);
      continue;
    }
    let bg = null;
    let reason = 'no opaque background';
    for (let node = el; node && node.nodeType === 1; node = node.parentElement) {
      const c = parse(getComputedStyle(node).backgroundColor);
      if (!c || c.a === 0) continue;
      if (c.a === 1) bg = c;
      else reason = 'background alpha';
      break;
    }
    checked += 1;
    if (!bg) {
      failures.push([key, reason]);
      continue;
    }
    const [hi, lo] = [lum(fg), lum(bg)].sort((a, b) => b - a);
    const ratio = (hi + 0.05) / (lo + 0.05);
    const px = parseFloat(cs.fontSize);
    const large = px >= 24 || (px >= 18.66 && Number(cs.fontWeight) >= 700);
    if (ratio < (large ? 3 : 4.5)) failures.push([key, Math.round(ratio * 100) / 100]);
  }
  return { checked, failures };
}

const CONTRAST_STATES = [
  ['state-scenes', { state: ['state-scenes'] }, '#game button[data-option]', 8],
  ['state-pending', { state: ['state-pending'] }, '#game [data-key="pending"]', 6],
  ['state-outcome', { state: ['state-outcome'] }, '#game [data-key="board"] dd', 10],
  ['state-season-end', { state: ['state-season-end'] }, '#game [data-key="result"] li', 8],
  ['state-queue with a queued join', { state: ['state-queue'], seat: ['seat-queued'] }, '#seat [data-key="seat:wait"]', 3],
  ['state-day0', { state: ['state-day0'] }, '#game button[data-key="next-day"]', 4],
  ['state-not-in-time', { state: ['state-not-in-time'] }, '#game [data-key="not-in-time"]', 6],
  ['state-scene-failed', { state: ['state-scene-failed'] }, '#game [data-key="failed"]', 4],
  ['a network-failed read', { state: ['network'] }, '#status:not(:empty)', 3],
];

test.describe('WCAG AA text contrast', () => {
  for (const [name, plan, ready, least] of CONTRAST_STATES) {
    test(`every text of ${name} is checkable and has a ratio of 4.5 (3 when large)`, async ({ page }) => {
      await open(page, plan);
      await expect(page.locator(ready).first()).toBeVisible();
      if (name === 'a network-failed read') await expect(page.locator('#status')).toHaveText(R1.networkRead);
      const report = await page.evaluate(contrastReport);
      expect(report.checked).toBeGreaterThanOrEqual(least);
      expect(report.failures).toEqual([]);
    });
  }
});

// True when the shadow list <list> (a computed box-shadow) holds a ring of <color> of at least 3 px of spread.
function hasRing(list, color) {
  const shadows = list.match(/rgba?\([^)]*\)\s+-?[\d.]+px\s+-?[\d.]+px\s+-?[\d.]+px\s+-?[\d.]+px/g) ?? [];
  return shadows.some((s) => {
    const m = /^(rgba?\([^)]*\))\s+-?[\d.]+px\s+-?[\d.]+px\s+-?[\d.]+px\s+(-?[\d.]+)px$/.exec(s);
    return m !== null && m[1] === color && Number(m[2]) >= 3;
  });
}

test.describe('focus is always visible', () => {
  // Presses Tab until the element matching <selector> has focus (at most 20 presses), then reads the ring.
  async function tabTo(page, selector) {
    for (let i = 0; i < 20; i++) {
      await page.keyboard.press('Tab');
      if (await page.evaluate((s) => !!document.activeElement && document.activeElement.matches(s), selector)) return;
    }
    throw new Error(`Tab did not reach ${selector}`);
  }
  async function ringIsWarm(page) {
    const warm = await resolved(page, 'color', '--color-warm');
    return page.evaluate(
      ([w]) => {
        const cs = getComputedStyle(document.activeElement);
        return { shadow: cs.boxShadow, outline: cs.outlineWidth, outlineColor: cs.outlineColor, warm: w };
      },
      [warm],
    );
  }
  const shows = async (page) => {
    const got = await ringIsWarm(page);
    return hasRing(got.shadow, got.warm) || (parseFloat(got.outline) >= 3 && got.outlineColor === got.warm);
  };

  test('an option, New game and a seat button show a 3 px warm ring when focused by keyboard', async ({ page }) => {
    await open(page, { state: ['state-scenes'] });
    await expect(page.locator('#game button[data-option]').first()).toBeVisible();
    await expect(page.locator('#new-game')).toBeVisible();
    await expect(page.locator('#seat button[data-key="give-up"]')).toBeVisible();
    for (const selector of ['#new-game', '#seat button[data-key="give-up"]', '#game button[data-option]']) {
      await page.evaluate(() => document.activeElement && document.activeElement.blur());
      await tabTo(page, selector);
      await expect.poll(() => shows(page), { message: `ring on ${selector}` }).toBe(true);
    }
  });

  test('Next day shows the ring when focused by keyboard', async ({ page }) => {
    await open(page, { state: ['state-day0'] });
    const nextDay = page.locator('#game button[data-key="next-day"]');
    await expect(nextDay).toBeVisible();
    await page.evaluate(() => document.activeElement && document.activeElement.blur());
    await tabTo(page, '#game button[data-key="next-day"]');
    await expect.poll(() => shows(page), { message: 'ring on next-day' }).toBe(true);
  });

  test('a focused control that is not a button shows it too, because the rule is :focus', async ({ page }) => {
    await open(page, { state: ['state-scenes'] });
    await expect(page.locator('#game button[data-option]').first()).toBeVisible();
    await page.evaluate(() => {
      const probe = document.createElement('a');
      probe.href = '/ocurush/';
      probe.id = 'probe';
      probe.textContent = 'x';
      document.body.append(probe);
      probe.focus();
    });
    await expect.poll(() => shows(page)).toBe(true);
  });
});

test.describe('no sideways scroll', () => {
  const sideways = (page) => page.evaluate(() => Math.max(document.documentElement.scrollWidth, document.body.scrollWidth) - document.documentElement.clientWidth);
  const SIZES = [
    ['desktop', { width: 1280, height: 800 }],
    ['tablet', { width: 820, height: 1180 }],
  ];
  for (const [name, size] of SIZES) {
    test(`the ${name} view (${size.width} x ${size.height}) never scrolls sideways`, async ({ page }) => {
      await page.setViewportSize(size);
      const serve = await open(page, { state: ['state-scenes'] });
      await expect(page.locator('#game button[data-option]').first()).toBeVisible();
      expect(await sideways(page)).toBeLessThanOrEqual(0);
      for (const [fixtureName, ready] of [
        ['state-outcome', '#game [data-key="board"] dd'],
        ['state-season-end', '#game [data-key="result"] li'],
      ]) {
        serve.set('state', [fixtureName]);
        await page.reload();
        await expect(page.locator(ready).first()).toBeVisible();
        expect(await sideways(page)).toBeLessThanOrEqual(0);
      }
    });
  }
});
