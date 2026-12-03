import { defineConfig, devices } from '@playwright/test';

export default defineConfig({
    testDir: './e2e',
    outputDir: './test-results',
    workers: 1, // the tests share one data bucket
    use: {
        ...devices['Desktop Chrome'],
        baseURL: 'http://localhost:3100',
        ignoreHTTPSErrors: true, // the local API and fake OSM use a throwaway certificate
        trace: 'retain-on-failure',
    },
    webServer: {
        command: 'e2e/serve.sh',
        url: 'http://localhost:3100',
        timeout: 300_000, // the first run installs Moto and the Terraform providers
        reuseExistingServer: !process.env.CI,
        gracefulShutdown: { signal: 'SIGTERM', timeout: 5_000 },
    },
});
