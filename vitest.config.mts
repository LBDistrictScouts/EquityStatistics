import { defineConfig } from 'vitest/config';

export default defineConfig({
    test: {
        include: ['src/**/*.test.{ts,tsx}'],
        environment: 'jsdom',
        // Cookies are set with the Secure attribute, so the test page must be https.
        environmentOptions: { jsdom: { url: 'https://localhost:3000' } },
        globals: true,
        setupFiles: ['./vitest.setup.ts'],
    },
});
