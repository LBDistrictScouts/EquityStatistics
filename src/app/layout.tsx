import type { Metadata, Viewport } from 'next';
import type { ReactNode } from 'react';
import { config } from '@fortawesome/fontawesome-svg-core';
import '@fortawesome/fontawesome-svg-core/styles.css';
import './globals.scss';
import GreyScale from '../components/Layout/GreyScale';

// The stylesheet is imported above, so icons are sized correctly in the server-rendered HTML.
config.autoAddCss = false;

export const metadata: Metadata = {
    title: 'Equity Audit',
    description: 'Letchworth, Baldock & Ashwell Scouts - Equity Audit',
    manifest: '/manifest.json',
    icons: { icon: '/favicon.ico', apple: '/logo192.png' },
};

export const viewport: Viewport = {
    themeColor: '#000000',
};

export default function RootLayout({ children }: { children: ReactNode }) {
    return (
        <html lang="en">
            <body>
                <GreyScale>{children}</GreyScale>
            </body>
        </html>
    );
}
