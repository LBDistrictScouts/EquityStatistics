'use client';

import dynamic from 'next/dynamic';
import {Container} from 'react-bootstrap';
import './audit.scss';

function AuditMessage({children}: { children: string }) {
    return (
        <section className="text-center download-section content-section" id="audit">
            <Container className="content">
                <div className="col-lg-8 mx-auto">
                    <h1>Submit Data</h1>
                    <p>{children}</p>
                </div>
            </Container>
        </section>
    );
}

function AuditLoading() {
    return <AuditMessage>Connecting to the audit service…</AuditMessage>;
}

function AuditUnavailable() {
    return <AuditMessage>The audit service is currently unavailable. Please try again later.</AuditMessage>;
}

/**
 * The audit must only ever run in the browser: member data is never to pass through our server.
 * Its modules also contact the auth server as they load, so a failure there is caught here
 * rather than taking down the whole page.
 */
const OsmAudit = dynamic(
    () => import('./OsmAudit').then((mod) => mod.default).catch((error: unknown) => {
        console.error('Audit failed to load', error);
        return AuditUnavailable;
    }),
    {ssr: false, loading: AuditLoading},
);

export default function AuditLoader() {
    return <OsmAudit/>;
}
