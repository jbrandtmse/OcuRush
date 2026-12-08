// Shared settings of the Playwright suites; run through ci/e2e.sh, which sets OCR_BASE_URL to a
// throwaway stack on 127.0.0.1.
import { defineConfig, devices } from '@playwright/test';

const baseURL = process.env.OCR_BASE_URL ?? '';
if (!/^http:\/\/127\.0\.0\.1:[0-9]+$/.test(baseURL)) {
  throw new Error('OCR_BASE_URL must be http://127.0.0.1:<port>');
}

export default defineConfig({
  workers: 1,
  fullyParallel: false,
  retries: 0,
  reporter: 'list',
  outputDir: 'test-results',
  timeout: 100000,
  expect: { timeout: 15000 },
  use: { baseURL, timezoneId: 'America/Los_Angeles', trace: 'off', screenshot: 'off', video: 'off' },
  projects: [
    { name: 'contract', testDir: 'contract' },
    {
      name: 'desktop',
      testDir: 'e2e',
      testIgnore: 'tablet.spec.js',
      use: { ...devices['Desktop Chrome'], browserName: 'chromium', viewport: { width: 1280, height: 800 } },
    },
    {
      name: 'tablet',
      testDir: 'e2e',
      testMatch: 'tablet.spec.js',
      use: { browserName: 'chromium', viewport: { width: 820, height: 1180 }, hasTouch: true, isMobile: true },
    },
  ],
});
