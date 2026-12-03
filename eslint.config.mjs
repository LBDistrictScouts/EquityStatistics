import { defineConfig, globalIgnores } from 'eslint/config';
import nextVitals from 'eslint-config-next/core-web-vitals';

export default defineConfig([
    ...nextVitals,
    globalIgnores(['.next/**', '.e2e/**', 'out/**', 'build/**', 'bootstrap-studio/**', 'next-env.d.ts', 'src/**/assets/**']),
]);
