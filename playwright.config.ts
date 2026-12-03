import { loadEnvFile } from 'node:process';
import { defineConfig, devices } from '@playwright/test';

// The settings the site is, or was, built with. e2e/serve.sh reads the same file.
loadEnvFile(process.env.E2E_ENV_FILE ?? 'e2e/app.env');

const site = new URL(process.env.NEXT_PUBLIC_REDIRECT_URI!);

// A site built for a real environment uses real hostnames. Send those to the local servers in e2e/settings.py.
const localPorts = [
    [site, 3100],
    [new URL(process.env.NEXT_PUBLIC_ISSUER_URL!), 4443],
    [new URL(process.env.NEXT_PUBLIC_SUBMIT_URL!), 4444],
] as const;
const hostRules = localPorts
    .filter(([url]) => url.hostname !== 'localhost')
    .map(([url, port]) => `MAP ${url.hostname} 127.0.0.1:${port}`);
// Anything else fails, so a test can never reach the internet.
hostRules.push('MAP * ~NOTFOUND', 'EXCLUDE localhost', 'EXCLUDE 127.0.0.1');

export default defineConfig({
    testDir: './e2e',
    outputDir: './test-results',
    workers: 1, // the tests share one data bucket
    forbidOnly: !!process.env.CI,
    use: {
        ...devices['Desktop Chrome'],
        baseURL: site.origin,
        ignoreHTTPSErrors: true, // the local servers use a throwaway certificate
        launchOptions: { args: [`--host-resolver-rules=${hostRules.join(',')}`] },
        trace: 'retain-on-failure',
    },
    webServer: {
        command: 'e2e/serve.sh',
        url: `${site.protocol}//localhost:3100`,
        ignoreHTTPSErrors: true,
        timeout: 300_000, // the first run installs Moto and the Terraform providers
        reuseExistingServer: !process.env.CI,
        gracefulShutdown: { signal: 'SIGTERM', timeout: 5_000 },
    },
});
