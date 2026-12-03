import type { NextConfig } from 'next';

const nextConfig: NextConfig = {
    // Hosted as static files on S3 and CloudFront, so the build writes plain HTML, CSS and JS to out/.
    output: 'export',
    sassOptions: {
        // Bootstrap 5 and the Greyscale theme still use @import and the older colour functions.
        quietDeps: true,
        silenceDeprecations: ['import', 'global-builtin', 'color-functions', 'if-function'],
    },
};

export default nextConfig;
