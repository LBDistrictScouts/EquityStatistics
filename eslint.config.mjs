import { defineConfig, globalIgnores } from 'eslint/config';
import nextVitals from 'eslint-config-next/core-web-vitals';

export default defineConfig([
    ...nextVitals,
    {
        // The audit flow predates these rules; tidy it up when it can be tested against a live backend.
        rules: {
            'react-hooks/immutability': 'warn',
            'react-hooks/set-state-in-effect': 'warn',
        },
    },
    globalIgnores(['.next/**', '.e2e/**', 'out/**', 'build/**', 'bootstrap-studio/**', 'next-env.d.ts', 'src/**/assets/**']),
]);
