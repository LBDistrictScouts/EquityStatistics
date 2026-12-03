import { render, screen } from '@testing-library/react';
import Home from './page';

// Stands in for the auth server being down, which makes the audit module throw as it loads.
vi.mock('../components/Audit/OsmAudit', () => {
    throw new Error('auth server unreachable');
});

test('renders the page when the audit service is unavailable', async () => {
    vi.spyOn(console, 'error').mockImplementation(() => {});
    render(<Home />);

    expect(screen.getByRole('heading', { name: 'Equity Audit' })).toBeInTheDocument();
    expect(await screen.findByText(/audit service is currently unavailable/i)).toBeInTheDocument();
    expect(screen.getByRole('heading', { name: 'Contact us' })).toBeInTheDocument();
});
