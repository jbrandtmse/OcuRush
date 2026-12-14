// Story 4.3, the one motion module, live on the stack (Rule 3): with reduced motion nothing moves (no data-motion, no animation, no
// animation-frame request, a snow canvas that stays clear), with motion allowed the snow and the twinkle run, and a change of the
// preference mid-run stops both within 1 second. The header's #motion button (Story 8.2c) pauses and plays them again, is hidden while the preference
// is "reduce" and keeps the pause across a change of the preference. Failure messages hold counts and booleans only.
import { test, expect, openOnScene, R1 } from './support.js';
import { clearSeat } from '../contract/stack.js';

// Every test starts and ends with nobody seated: the page's own join takes the seat of a stack that is free.
test.beforeEach(() => clearSeat());
test.afterEach(() => clearSeat());

// Counts the page's calls of requestAnimationFrame, and records the state at the load event.
async function watchFrames(page) {
  await page.addInitScript(() => {
    window.__rafCalls = 0;
    const original = window.requestAnimationFrame.bind(window);
    window.requestAnimationFrame = (callback) => {
      window.__rafCalls += 1;
      return original(callback);
    };
    window.__sample = () => {
      const canvas = document.querySelector('#snow');
      let alpha = 0;
      if (canvas) {
        const data = canvas.getContext('2d').getImageData(0, 0, canvas.width, canvas.height).data;
        for (let i = 3; i < data.length; i += 4) if (data[i] > alpha) alpha = data[i];
      }
      return {
        frames: window.__rafCalls,
        animations: document.getAnimations().length,
        motion: document.documentElement.hasAttribute('data-motion'),
        alpha,
      };
    };
    window.addEventListener('load', () => {
      window.__atLoad = window.__sample();
    });
  });
}

const sample = (page) => page.evaluate(() => window.__sample());

// The conditions of reduced motion: no animation, no animation-frame request so far, a clear canvas and no data-motion.
async function expectAtRest(page, when) {
  const got = await sample(page);
  expect({ when, ...got }, `at rest ${when}`).toEqual({ when, frames: 0, animations: 0, motion: false, alpha: 0 });
}

test.describe('reduced motion at load and through a choice', () => {
  test.use({ reducedMotion: 'reduce' });

  test('nothing moves at load, on hover and focus, after the choice and at its outcome', async ({ page }) => {
    await watchFrames(page);
    await openOnScene(page);
    expect(await page.evaluate(() => window.__atLoad)).toEqual({ frames: 0, animations: 0, motion: false, alpha: 0 });
    await expectAtRest(page, 'on the scene');

    const option = page.locator('#game button[data-option]:not([aria-disabled="true"])').first();
    const sceneId = await option.getAttribute('data-scene');
    await option.hover();
    await expectAtRest(page, 'after hover');
    expect(await option.evaluate((el) => getComputedStyle(el).transform)).toBe('none');
    await option.focus();
    await expectAtRest(page, 'after focus');
    await option.click();
    await expectAtRest(page, 'after the choice');
    await expect(page.locator(`[data-key="scene:${sceneId}"] [data-key="outcome"]`)).toBeVisible({ timeout: 30000 });
    await expectAtRest(page, 'at the outcome');
    // and the page stays at rest for a while longer
    await page.waitForTimeout(700);
    await expectAtRest(page, 'a moment later');
  });
});

test.describe('the pause button under reduced motion', () => {
  test.use({ reducedMotion: 'reduce' });

  test('is hidden at load, shows when the preference allows motion again, and keeps its pause through a change of the preference', async ({ page }) => {
    await watchFrames(page);
    await page.goto('/ocurush/');
    const button = page.locator('#motion');
    await expect(page.locator('#game button[data-key="next-day"]')).toBeVisible();
    await expect(button).toBeHidden();
    await expectAtRest(page, 'with the button hidden');

    await page.emulateMedia({ reducedMotion: 'no-preference' });
    await expect(button).toBeVisible();
    await expect(button).toHaveText(R1.motionPause);
    await expect(page.locator('html')).toHaveAttribute('data-motion', 'on');
    await button.click();
    await expect(button).toHaveText(R1.motionPlay);
    await expect(page.locator('html')).not.toHaveAttribute('data-motion', /.*/);

    await page.emulateMedia({ reducedMotion: 'reduce' });
    await expect(button).toBeHidden();
    await page.emulateMedia({ reducedMotion: 'no-preference' });
    await expect(button).toBeVisible();
    await expect(button).toHaveText(R1.motionPlay);
    await expect(page.locator('html')).not.toHaveAttribute('data-motion', /.*/);
    const paused = (await sample(page)).frames;
    await page.waitForTimeout(700);
    expect((await sample(page)).frames).toBe(paused);
  });
});

test.describe('motion allowed', () => {
  test.use({ reducedMotion: 'no-preference' });

  test('the control: data-motion is on, frames are requested, the snow changes and the lights twinkle', async ({ page }) => {
    await watchFrames(page);
    await page.goto('/ocurush/');
    await expect(page.locator('#game button[data-key="next-day"]')).toBeVisible();
    await expect(page.locator('html')).toHaveAttribute('data-motion', 'on');
    const first = await sample(page);
    const shotA = await page.evaluate(() => document.querySelector('#snow').toDataURL());
    await page.waitForTimeout(300);
    const second = await sample(page);
    const shotB = await page.evaluate(() => document.querySelector('#snow').toDataURL());
    expect(second.frames).toBeGreaterThan(first.frames);
    expect(shotB === shotA).toBe(false);
    expect(second.animations).toBeGreaterThan(0);
    expect(second.alpha).toBeGreaterThan(0);
    const twinkling = await page.evaluate(() => document.querySelectorAll('#frame .bulb').length > 0 && document.getAnimations().some((a) => a.effect && a.effect.target && a.effect.target.matches('#frame .bulb')));
    expect(twinkling).toBe(true);

    // the flakes are drawn in the --color-snow token
    const flake = await page.evaluate(() => {
      const canvas = document.querySelector('#snow');
      const data = canvas.getContext('2d').getImageData(0, 0, canvas.width, canvas.height).data;
      let best = 0;
      for (let i = 3; i < data.length; i += 4) if (data[i] > data[best + 3]) best = i - 3;
      const probe = document.createElement('div');
      probe.style.color = 'var(--color-snow)';
      document.body.append(probe);
      const token = getComputedStyle(probe).color.match(/\d+/g).map(Number);
      probe.remove();
      return { alpha: data[best + 3], channels: [0, 1, 2].map((c) => Math.abs(data[best + c] - token[c])) };
    });
    expect(flake.alpha).toBeGreaterThanOrEqual(100);
    expect(Math.max(...flake.channels)).toBeLessThanOrEqual(8);

    // a button lifts on hover, over the --motion-choice duration
    const nextDay = page.locator('#game button[data-key="next-day"]');
    await nextDay.hover();
    await expect.poll(() => nextDay.evaluate((el) => getComputedStyle(el).transform)).not.toBe('none');
    const durations = await nextDay.evaluate((el) => getComputedStyle(el).transitionDuration.split(', '));
    expect(durations.length).toBeGreaterThan(0);
    expect(durations.filter((d) => d !== '0.15s')).toEqual([]);
  });

  test('the pause button stops the snow and the twinkle and plays them again', async ({ page }) => {
    await watchFrames(page);
    await page.goto('/ocurush/');
    const button = page.locator('#motion');
    await expect(page.locator('html')).toHaveAttribute('data-motion', 'on');
    await expect(button).toBeVisible();
    await expect(button).toHaveText(R1.motionPause);

    await button.click();
    await expect(button).toHaveText(R1.motionPlay);
    await expect(page.locator('html')).not.toHaveAttribute('data-motion', /.*/);
    await expect
      .poll(async () => {
        const got = await sample(page);
        return { animations: got.animations, motion: got.motion, alpha: got.alpha };
      }, { timeout: 1000, intervals: [50] })
      .toEqual({ animations: 0, motion: false, alpha: 0 });
    const stopped = (await sample(page)).frames;
    await page.waitForTimeout(1000);
    expect((await sample(page)).frames).toBe(stopped);

    await button.click();
    await expect(button).toHaveText(R1.motionPause);
    await expect(page.locator('html')).toHaveAttribute('data-motion', 'on');
    await expect.poll(async () => (await sample(page)).frames, { timeout: 2000 }).toBeGreaterThan(stopped);
    await expect.poll(async () => (await sample(page)).animations, { timeout: 2000 }).toBeGreaterThan(0);
    await expect.poll(async () => (await sample(page)).alpha, { timeout: 2000 }).toBeGreaterThan(0);
  });

  test('a change of the viewport width rebuilds the snow canvas', async ({ page }) => {
    await page.goto('/ocurush/');
    await expect(page.locator('html')).toHaveAttribute('data-motion', 'on');
    await expect(page.locator('#game button[data-key="next-day"]')).toBeVisible();
    const size = () =>
      page.evaluate(() => {
        const canvas = document.querySelector('#snow');
        const dpr = Math.min(window.devicePixelRatio || 1, 2);
        return { match: canvas.width === Math.round(canvas.getBoundingClientRect().width * dpr), width: canvas.width };
      });
    const before = await size();
    await page.setViewportSize({ width: 700, height: 800 });
    await expect.poll(async () => (await size()).width !== before.width && (await size()).match).toBe(true);
  });

  test('the chosen card settles over --motion-choice when the choice is made', async ({ page }) => {
    await openOnScene(page);
    const option = page.locator('#game button[data-option]:not([aria-disabled="true"])').first();
    await option.click();
    const chosen = page.locator('#game [data-key="chosen"]');
    await expect(chosen).toBeVisible({ timeout: 30000 });
    const names = await chosen.evaluate((el) => el.getAnimations().map((a) => a.animationName));
    expect(names).toContain('settle');
  });

  test('turning on reduced motion mid-run stops the snow and the twinkle within 1 second', async ({ page }) => {
    await watchFrames(page);
    await page.goto('/ocurush/');
    await expect(page.locator('#game button[data-key="next-day"]')).toBeVisible();
    await expect(page.locator('html')).toHaveAttribute('data-motion', 'on');
    const before = await sample(page);
    await page.waitForTimeout(300);
    const running = await sample(page);
    expect(running.frames).toBeGreaterThan(before.frames);
    expect(running.animations).toBeGreaterThan(0);

    await page.emulateMedia({ reducedMotion: 'reduce' });
    await expect
      .poll(async () => {
        const got = await sample(page);
        return { animations: got.animations, motion: got.motion, alpha: got.alpha };
      }, { timeout: 1000, intervals: [50] })
      .toEqual({ animations: 0, motion: false, alpha: 0 });
    // no new frame request from here on
    const stopped = (await sample(page)).frames;
    await page.waitForTimeout(1000);
    expect((await sample(page)).frames).toBe(stopped);

    // and turning motion back on starts both again
    await page.emulateMedia({ reducedMotion: 'no-preference' });
    await expect(page.locator('html')).toHaveAttribute('data-motion', 'on');
    await expect.poll(async () => (await sample(page)).frames, { timeout: 2000 }).toBeGreaterThan(stopped);
  });
});
