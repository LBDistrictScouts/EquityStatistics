import { expect, test, type APIRequestContext, type Page } from '@playwright/test';

const SITE_ORIGIN = new URL(process.env.NEXT_PUBLIC_REDIRECT_URI!).origin;
// Requests made by the tests themselves go straight to the local gateway, whatever the site's hostnames are.
const API = `https://localhost:4444${new URL(process.env.NEXT_PUBLIC_SUBMIT_URL!).pathname.replace(/\/submit$/, '')}`;
const BUCKET = 'http://localhost:4566/e2e-equity-data';
// The bucket is private. Moto wants to see a signature but doesn't verify it.
const AS_OWNER = {
    headers: {
        Authorization: 'AWS4-HMAC-SHA256 Credential=testing/20260101/eu-west-1/s3/aws4_request, SignedHeaders=host, Signature=unchecked',
    },
};

async function submissionKeys(request: APIRequestContext) {
    const listing = await (await request.get(`${BUCKET}?list-type=2`, AS_OWNER)).text();
    return [...listing.matchAll(/<Key>(.*?)<\/Key>/g)].map((match) => match[1]);
}

async function logIn(page: Page, name: string) {
    await page.goto('/');
    await page.getByRole('button', { name: 'Authenticate' }).click();
    await page.getByRole('link', { name: `Log in as ${name}` }).click();
    await page.getByRole('button', { name: 'Select OSM Section & Term' }).click();
}

async function logInAndChooseCubs(page: Page) {
    await logIn(page, 'Test Leader');
    await page.getByLabel('Select OSM Section', { exact: true }).selectOption({ label: '1st Testville: Test Cubs (cubs)' });
    await page.getByRole('button', { name: 'Submit' }).click();
    await expect(page.getByRole('cell', { name: 'Ann Fictional' })).toBeVisible();
}

test('a leader logs in, reviews members and submits anonymised data', async ({ page, request }) => {
    const before = await submissionKeys(request);
    await logInAndChooseCubs(page);

    // Adults and young leaders are left out.
    await expect(page.getByText('Adult Fictional')).toHaveCount(0);
    await expect(page.getByText('Filtered out 1 Adults & Young Leaders.')).toBeVisible();

    const cat = page.getByRole('row', { name: 'Cat Fictional' }).getByRole('checkbox');
    await expect(page.getByText('3 Records')).toBeVisible();
    await cat.uncheck();
    await expect(page.getByText('2 Records')).toBeVisible();
    await cat.check();
    await expect(page.getByText('3 Records')).toBeVisible();
    await cat.uncheck();
    await expect(page.getByText('2 Records')).toBeVisible();
    await page.getByRole('button', { name: 'Send Data' }).click();
    await expect(page.getByText(/^File .+\.json saved successfully\.$/)).toBeVisible();

    const added = (await submissionKeys(request)).filter((key) => !before.includes(key));
    expect(added).toHaveLength(1);
    const stored = await (await request.get(`${BUCKET}/${added[0]}`, AS_OWNER)).json();

    // An exact match, so any extra personal data in the submission fails the test.
    expect(stored).toEqual({
        groupId: 9,
        groupName: '1st Testville',
        sectionId: 102,
        sectionName: 'Test Cubs',
        sectionType: 'cubs',
        userId: 3,
        userName: 'Test Leader',
        userEmail: 'leader@example.com',
        submissionTimestamp: expect.any(String),
        members: [
            // The member's own postcode wins over a contact's, and the doctor's is ignored.
            { memberId: 11, sectionId: 102, ageYears: 9, ageMonths: 2, selectedPostcode: 'SG6 1AA', otherPostcodes: ['SG6 3AA', 'SG6 1AA'] },
            // Postcodes typed without a space are tidied up.
            { memberId: 12, sectionId: 102, ageYears: 9, ageMonths: 2, selectedPostcode: 'SG18 8AB', otherPostcodes: ['SG18 8AB'] },
        ],
    });
});

test('a leader with one section can continue without changing the form', async ({ page }) => {
    await logIn(page, 'Single Section Leader');
    await expect(page.getByLabel('Select OSM Section', { exact: true })).toContainText('Test Cubs');
    await page.getByRole('button', { name: 'Submit' }).click();

    await expect(page.getByRole('cell', { name: 'Ann Fictional' })).toBeVisible();
});

test('the section form reopens on the saved section', async ({ page }) => {
    await logInAndChooseCubs(page);
    await page.getByRole('button', { name: 'Change Section & Term' }).click();

    await expect(page.getByLabel('Select OSM Section', { exact: true })).toHaveValue('102');
    await expect(page.getByLabel('Select OSM Section Term')).toHaveValue('501');
});

// What the app sends for a member with no postcode in OSM: there is no selectedPostcode.
const MEMBER = { memberId: 1, sectionId: 102, ageYears: 9, ageMonths: 2, otherPostcodes: [] };
const SUBMISSION = {
    groupId: 9,
    groupName: '1st Testville',
    sectionId: 102,
    sectionName: 'Test Cubs',
    sectionType: 'cubs',
    userId: 3,
    userName: 'Test Leader',
    userEmail: 'leader@example.com',
    submissionTimestamp: '2026-01-01T00:00:00.000Z',
    members: [MEMBER],
};

test('the API accepts a member without a postcode', async ({ request }) => {
    const before = await submissionKeys(request);
    const response = await request.post(`${API}/submit`, { data: SUBMISSION });

    expect(response.status()).toBe(200);
    expect(await submissionKeys(request)).toHaveLength(before.length + 1);
});

test('the API rejects a submission that includes names', async ({ request }) => {
    const before = await submissionKeys(request);
    const response = await request.post(`${API}/submit`, {
        data: { ...SUBMISSION, members: [{ ...MEMBER, firstName: 'Ann' }] },
    });

    expect(response.status()).toBe(400);
    expect(await submissionKeys(request)).toEqual(before);
});

test('the API rejects incomplete submissions', async ({ request }) => {
    const before = await submissionKeys(request);
    const without = (record: object, field: string) =>
        Object.fromEntries(Object.entries(record).filter(([key]) => key !== field));
    const incomplete = [
        {},
        { members: [{}] },
        ...Object.keys(SUBMISSION).map((field) => without(SUBMISSION, field)),
        ...Object.keys(MEMBER).map((field) => ({ ...SUBMISSION, members: [without(MEMBER, field)] })),
    ];

    for (const data of incomplete) {
        const response = await request.post(`${API}/submit`, { data });
        expect(response.status(), JSON.stringify(data)).toBe(400);
    }
    expect(await submissionKeys(request)).toEqual(before);
});

test('the API only allows browsers on the configured origins', async ({ request }) => {
    const allowedOrigin = async (origin: string) => {
        const response = await request.get(`${API}/auth/.well-known/openid-configuration`, { headers: { Origin: origin } });
        expect(response.status()).toBe(200);
        return response.headers()['access-control-allow-origin'];
    };

    expect(await allowedOrigin(SITE_ORIGIN)).toBe(SITE_ORIGIN);
    expect(await allowedOrigin('https://elsewhere.example')).toBeUndefined();
});
