// Browser check of the site statistics (GoatCounter: assets/js/count.js,
// assets/js/reading-depth.js, layouts/partials/site-stats.html) against the
// production build in public/. Run from the workspace (~/dev/flary), port
// 1314 free; without SITE the compose uses ./prod:
//   podman compose -p flary-agent --profile build run --rm build
//   HUGO_PORT=1314 podman compose -p flary-agent --profile backstop run --rm -e NODE_PATH=/usr/local/lib/node_modules/backstopjs/node_modules --entrypoint node backstop /src/tests/site-stats-check.js
// For a worktree, put SITE=.worktrees/prod--<topic> in front of both.
// Rerun it after every count.js upgrade, the depth cases g-m most of all.
//
// Guarantees:
// G1 one `session` event per counted page view, right after it: path session, title Sesja, no referrer, no query string (a, f-i, k, l, n).
// G2 the page view unchanged: once per page, referrer and query string kept (a, d, f, l).
// G3 depth events unchanged (g-m).
// G4 nothing at all with GPC, Do Not Track, the opt-out or on localhost (b, c, e, j, n-q).
//
// What it guards (case letters below):
// a-f page view: once per page; none with GPC (b) or Do Not Track (c); the pixel without JavaScript (d); none on localhost (e); only once a hidden tab is shown (f).
// a-n session event: one after every page view sent by the script, none where the page view is not sent; none from the pixel (d).
// g-i reading depth: 25/50/75/100 on a long article, only 100 on a short article, Subskrybuj and the home page, at phone and desktop width; each step once; the layout does not move.
// j-k no depth events with GPC or Do Not Track, none without IntersectionObserver; the session event still goes without it (k).
// l   depth and session events send no referrer and no query string; the page view keeps both.
// m   each step counts once even when the observer delivers its entries twice.
// n-q the #toggle-site-stats opt-out: a click switches off and on, later pages send nothing; the hash opened or typed toggles once and is cleared; with GPC only the signal text; blocked storage: the cannot-be-saved text, no exception.
// every case: no request leaves the machine, no alert(), no error from the statistics scripts.
//
// A hugo server in the production environment stops at the decap-config
// guard (baseURL must be magazynflary.pl), so this script serves public/
// itself on 127.0.0.1:$HUGO_PORT (default 1314; must be free).
// No request leaves the machine: the resolver maps flary.test to 127.0.0.1 and
// every other host except localhost to NOTFOUND; on top of that every request
// whose host is not flary.test/localhost is intercepted - the endpoint gets a
// 204 and is recorded, the rest is aborted. CDP Network events record
// requests that might bypass interception (sendBeacon).
const puppeteer = require('puppeteer');

const PORT = process.env.HUGO_PORT || '1314';
const ENDPOINT_HOST = 'static.magazynflary.pl';
const ARTICLE = '/2026/09/01/nierówności-z-czym-się-wiążą-jak-je-zniwelować-i-nie-zrobić-sobie-krzywdy/';
const LOCAL = new Set(['flary.test', 'localhost', '127.0.0.1']);

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

const http = require('http');
const fs = require('fs');
const path = require('path');
const ROOT = path.resolve(process.env.PUBLIC_DIR || '/src/public');
const TYPES = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript', '.css': 'text/css',
    '.png': 'image/png', '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.webp': 'image/webp',
    '.svg': 'image/svg+xml', '.xml': 'application/xml', '.json': 'application/json',
    '.woff2': 'font/woff2', '.ico': 'image/x-icon', '.gif': 'image/gif' };
function serve(req, res) {
    let p;
    try { p = decodeURIComponent(new URL(req.url, 'http://x').pathname); } catch (e) { res.writeHead(400); return res.end(); }
    let file = path.resolve(ROOT, '.' + p);
    if (file !== ROOT && !file.startsWith(ROOT + path.sep)) { res.writeHead(403); return res.end(); }
    if (fs.existsSync(file) && fs.statSync(file).isDirectory()) file = path.join(file, 'index.html');
    if (!fs.existsSync(file)) { res.writeHead(404); return res.end('not found'); }
    res.writeHead(200, { 'Content-Type': TYPES[path.extname(file)] || 'application/octet-stream' });
    fs.createReadStream(file).pipe(res);
}

async function run(browser, { name, url, js = true, init = null, after = null, viewport = null, referer = undefined }) {
    const context = await (browser.createBrowserContext ? browser.createBrowserContext() : browser.createIncognitoBrowserContext());
    const page = await context.newPage();
    if (viewport) await page.setViewport(viewport);
    const intercepted = [];   // endpoint requests answered 204 by interception
    const seen = [];          // endpoint requests seen by CDP (any path)
    const leaked = [];        // non-local requests that were not blocked
    const aborted = [];
    const errors = [];
    let bundle = null;

    const cdp = await page.target().createCDPSession();
    await cdp.send('Network.enable');
    const pending = new Map();
    cdp.on('Network.requestWillBeSent', (e) => {
        const u = new URL(e.request.url);
        if (u.hostname === ENDPOINT_HOST) seen.push({ id: e.requestId, url: e.request.url, type: e.type, method: e.request.method });
        if (!LOCAL.has(u.hostname) && u.protocol.startsWith('http')) pending.set(e.requestId, e.request.url);
    });
    cdp.on('Network.loadingFailed', (e) => pending.delete(e.requestId));
    cdp.on('Network.responseReceived', (e) => {
        if (!pending.has(e.requestId)) return;
        // A response to a non-local request must come from our interception
        // (204 for the endpoint); anything else would be a leak.
        const u = new URL(e.response.url);
        if (!(u.hostname === ENDPOINT_HOST && e.response.status === 204)) leaked.push(e.response.url);
        pending.delete(e.requestId);
    });

    await page.setRequestInterception(true);
    page.on('request', (req) => {
        const u = new URL(req.url());
        if (LOCAL.has(u.hostname) || u.protocol === 'data:') return req.continue();
        if (u.hostname === ENDPOINT_HOST) {
            intercepted.push({ url: req.url(), type: req.resourceType(), method: req.method() });
            return req.respond({ status: 204, body: '' });
        }
        aborted.push(u.hostname);
        return req.abort();
    });
    page.on('response', (res) => {
        if (/\/js\/site-stats\.min\.[0-9a-f]+\.js$/.test(res.url())) bundle = res.status();
    });
    page.on('console', (m) => {
        if (m.type() !== 'error') return;
        const loc = (m.location() && m.location().url) || '';
        // Aborted third-party requests (counter.dev) log "Failed to load
        // resource" with their URL; anything else counts.
        if (loc && !LOCAL.has(new URL(loc).hostname)) return;
        errors.push(m.text() + (loc ? ' <' + loc + '>' : ''));
    });
    page.on('pageerror', (e) => errors.push(String(e) + ' @ ' + String((e && e.stack) || '').split('\n').slice(1, 3).join(' | ')));

    await page.setJavaScriptEnabled(js);
    if (init) await page.evaluateOnNewDocument(init);
    const dialogs = [];
    page.on('dialog', (d) => { dialogs.push(d.type() + ': ' + d.message()); d.dismiss().catch(() => {}); });
    await page.goto(url, { waitUntil: 'load', referer });
    await sleep(1500);
    let extra = null;
    if (after) extra = await after(page, intercepted);
    await sleep(500);
    const gcReady = js ? await page.evaluate(() => typeof (window.goatcounter && window.goatcounter.count)) : 'n/a';
    const pathname = new URL(url).pathname;
    // Page views have no e=; depth events carry e=true and p=depth/NN/<path>,
    // the session event e=true and p=session.
    const kind = (r) => { const q = new URL(r.url).searchParams;
        return !q.get('e') ? 'view' : q.get('p') === 'session' ? 'session' : 'depth'; };
    const kinds = intercepted.map(kind);
    const fields = (r) => { const q = new URL(r.url).searchParams; return { p: q.get('p'), t: q.get('t'), r: q.get('r'), q: q.get('q') }; };
    const views = intercepted.filter((r) => kind(r) === 'view');
    const ps = views.map((r) => new URL(r.url).searchParams.get('p'));
    const events = intercepted.filter((r) => kind(r) === 'depth').map(fields);
    const sessions = intercepted.filter((r) => kind(r) === 'session').map(fields);
    const viewRQ = views.map((r) => { const q = new URL(r.url).searchParams; return { r: q.get('r'), q: q.get('q') }; });
    await context.close();
    return { name, url, js, intercepted: intercepted.length, views: views.length, events, sessions, kinds, viewRQ, dialogs,
        types: intercepted.map((r) => r.type + '/' + r.method),
        seen: seen.length, ps, pathOk: ps.every((p) => p === pathname), pathname, bundle, gcReady,
        errors, leaked, pending: [...pending.values()], aborted: [...new Set(aborted)], extra };
}

(async () => {
    const server = http.createServer(serve);
    await new Promise((resolve, reject) => { server.once('error', reject); server.listen(Number(PORT), '127.0.0.1', resolve); });
    const browser = await puppeteer.launch({
        headless: 'new',
        args: ['--no-sandbox',
            '--host-resolver-rules=MAP flary.test 127.0.0.1, MAP * ~NOTFOUND, EXCLUDE localhost'],
    });
    console.log(await browser.version());
    const base = `http://flary.test:${PORT}`;
    const gpc = () => Object.defineProperty(Navigator.prototype, 'globalPrivacyControl', { get: () => true, configurable: true });
    const dnt = () => Object.defineProperty(Navigator.prototype, 'doNotTrack', { get: () => '1', configurable: true });
    const hidden = () => {
        window.__vis = 'hidden';
        Object.defineProperty(Document.prototype, 'visibilityState', { get: () => window.__vis, configurable: true });
    };
    // Session events among the endpoint requests from index `from` on.
    const sessionsIn = (intercepted, from) => intercepted.slice(from)
        .filter((r) => { const q = new URL(r.url).searchParams; return q.get('e') && q.get('p') === 'session'; }).length;
    const showLater = async (page, intercepted) => {
        const before = intercepted.length;
        const marksHidden = await page.evaluate(() => document.querySelectorAll('span[data-depth-step]').length);
        await page.evaluate(() => { window.__vis = 'visible'; document.dispatchEvent(new Event('visibilitychange')); });
        await sleep(1000);
        const marksShown = await page.evaluate(() => document.querySelectorAll('span[data-depth-step]').length);
        return { whileHidden: before, afterShown: intercepted.length, sessionsShown: sessionsIn(intercepted, before), marksHidden, marksShown };
    };
    // Reading depth: scroll down in steps of a third of the viewport, back to
    // the top, down again. After each step the fired steps must be exactly
    // the markers whose top the viewport bottom has reached so far (none
    // early, none missed); each step once. Then the markers are removed and
    // the box and page heights compared (markers must not change layout).
    const depthEvents = (intercepted) => intercepted
        .filter((r) => new URL(r.url).searchParams.get('e') && new URL(r.url).searchParams.get('p') !== 'session')
        .map((r) => new URL(r.url).searchParams.get('p').split('/')[1]);
    const scrollDepth = async (page, intercepted) => {
        const state = () => page.evaluate(() => {
            const marks = [...document.querySelectorAll('span[data-depth-step]')].map((m) => ({
                step: m.getAttribute('data-depth-step'), top: m.getBoundingClientRect().top + scrollY }));
            return { marks, bottom: scrollY + innerHeight, max: document.documentElement.scrollHeight };
        });
        const mismatches = [];
        let reached = 0;
        let s = await state();
        const pass = async () => {
            for (;;) {
                s = await state();
                reached = Math.max(reached, s.bottom);
                const fired = depthEvents(intercepted);
                const due = s.marks.filter((m) => m.top < reached - 2).map((m) => m.step);
                const near = s.marks.some((m) => Math.abs(m.top - reached) <= 2);
                if (!near && [...fired].sort().join() !== [...due].sort().join())
                    mismatches.push({ reached, fired, due });
                if (s.bottom >= s.max - 1) break;
                await page.evaluate(() => window.scrollBy(0, Math.round(innerHeight / 3)));
                await sleep(350);
            }
        };
        await pass();
        const firstPass = depthEvents(intercepted);
        await page.evaluate(() => window.scrollTo(0, 0));
        await sleep(400);
        await pass();
        const layout = await page.evaluate(() => {
            const box = document.querySelector('[data-depth]') || document.querySelector('main');
            const m100 = box.querySelector('span[data-depth-step="100"]');
            // Distance from the bottom of the last text line to the 100 marker.
            const last = box.lastElementChild;
            let lastLine = null;
            if (last) { const r = document.createRange(); r.selectNodeContents(last); const rects = r.getClientRects();
                if (rects.length) lastLine = rects[rects.length - 1].bottom; }
            const gap = m100 && lastLine !== null ? Math.round(m100.getBoundingClientRect().top - lastLine) : null;
            const before = { box: box.getBoundingClientRect().height, page: document.documentElement.scrollHeight,
                width: document.documentElement.scrollWidth };
            box.querySelectorAll('span[data-depth-step]').forEach((m) => m.remove());
            const after = { box: box.getBoundingClientRect().height, page: document.documentElement.scrollHeight,
                width: document.documentElement.scrollWidth };
            return { box: box.tagName.toLowerCase() + (box.className ? '.' + box.className : ''),
                gap100: gap, same: JSON.stringify(before) === JSON.stringify(after), before, after,
                innerWidth };
        });
        return { markers: s.marks.map((m) => m.step), firstPass, final: depthEvents(intercepted), mismatches, layout };
    };
    const LONG = '/2026/09/01/nierówności-z-czym-się-wiążą-jak-je-zniwelować-i-nie-zrobić-sobie-krzywdy/';
    const SHORT = '/2026/12/01/przyszłość-już-tu-jest-słowo-od-redakcji/';
    const phone = { width: 390, height: 844, isMobile: true, hasTouch: true, deviceScaleFactor: 1 };
    const desktop = { width: 1280, height: 800 };
    const depthCase = (name, p, viewport, depth) => ({ name, url: `${base}${encodeURI(p)}`, viewport, after: scrollDepth, want: 1, depth });
    // Opt-out (#toggle-site-stats in the privacy policy).
    const POLICY = '/polityka-prywatnosci/';
    const LINK = 'a[href="#toggle-site-stats"]';
    const ON = 'Nasz licznik w tej przeglądarce: włączony.';
    const OFF = 'Nasz licznik w tej przeglądarce: wyłączony.';
    const SIGNAL = 'Twoja przeglądarka wysyła sygnał Global Privacy Control lub Do Not Track – nasz licznik nie liczy Twoich wizyt.';
    const NOSAVE = 'Tego ustawienia nie da się zapisać w tej przeglądarce.';
    const recordHistory = () => { window.__h0 = history.length; };
    const look = (page) => page.evaluate(() => {
        const st = [...document.querySelectorAll('[role="status"]')];
        let skip;
        try { skip = localStorage.getItem('skipgc'); } catch (e) { skip = 'throws'; }
        const a = document.querySelector('a[href="#toggle-site-stats"]');
        return { status: st.map((s) => s.textContent), statusAfterLinkParagraph: !!(a && st[0] && a.parentNode.nextElementSibling === st[0]),
            skip, hash: location.hash, history: history.length, h0: window.__h0 };
    });
    const toEnd = async (page) => { await page.evaluate(() => window.scrollTo(0, document.documentElement.scrollHeight)); await sleep(800); };
    const visit = async (page, p) => { await page.goto(`${base}${p}`, { waitUntil: 'load' }); await sleep(1200); };
    const clickFlow = async (page, intercepted) => {
        const out = {};
        out.load = await look(page); out.loadHits = intercepted.length; out.loadSessions = sessionsIn(intercepted, 0);
        await page.click(LINK); await sleep(400);
        out.click1 = await look(page);
        let n = intercepted.length;
        await visit(page, '/subskrybuj/'); await toEnd(page);
        out.offNextPageHits = intercepted.length - n;
        n = intercepted.length;
        await visit(page, POLICY);
        out.reload = await look(page); out.offPolicyHits = intercepted.length - n;
        await page.click(LINK); await sleep(400);
        out.click2 = await look(page);
        n = intercepted.length;
        await visit(page, '/subskrybuj/'); await toEnd(page);
        out.onNextPageHits = intercepted.length - n; out.onNextPageSessions = sessionsIn(intercepted, n);
        return out;
    };
    const openFlow = async (page, intercepted) => {
        const out = { open: await look(page), openHits: intercepted.length };
        await page.reload({ waitUntil: 'load' }); await sleep(1200);
        out.reload = await look(page); out.reloadHits = intercepted.length - out.openHits;
        return out;
    };
    const hashFlow = async (page, intercepted) => {
        const out = { load: await look(page) };
        await page.evaluate(() => { location.hash = '#toggle-site-stats'; }); await sleep(400);
        out.typed = await look(page);
        await page.evaluate(() => { location.hash = '#toggle-site-stats'; }); await sleep(400);
        out.typedAgain = await look(page);
        return out;
    };
    const clickNoop = async (page, intercepted) => {
        const out = { load: await look(page) };
        await page.click(LINK); await sleep(400);
        out.click = await look(page);
        await visit(page, '/subskrybuj/'); await toEnd(page);
        out.hits = intercepted.length;
        return out;
    };
    const blockStorage = () => Object.defineProperty(window, 'localStorage', {
        get() { throw new DOMException('blocked', 'SecurityError'); }, configurable: true });
    const optOutCases = [
        { name: 'n click on the policy link: off, next pages silent, click again: on', url: `${base}${POLICY}`,
            after: clickFlow, check: (x) => x.load.status.join() === ON && x.load.statusAfterLinkParagraph
                && x.loadHits === 2 && x.loadSessions === 1
                && x.click1.status.join() === OFF && x.click1.skip === 't' && x.click1.hash === '' && x.click1.history === x.load.history
                && x.offNextPageHits === 0 && x.offPolicyHits === 0 && x.reload.status.join() === OFF
                && x.click2.status.join() === ON && x.click2.skip === null && x.onNextPageHits === 3 && x.onNextPageSessions === 1 },
        { name: 'o open the policy with #toggle-site-stats: one toggle, no alert, hash cleared, history unchanged',
            url: `${base}${POLICY}#toggle-site-stats`, init: recordHistory, after: openFlow,
            check: (x) => x.open.status.join() === OFF && x.open.skip === 't' && x.open.hash === '' && x.open.history === x.open.h0
                && x.openHits === 0 && x.reload.status.join() === OFF && x.reload.skip === 't' && x.reloadHits === 0 },
        { name: 'o2 hash typed on the policy page: one toggle each time, hash cleared', url: `${base}${POLICY}`, after: hashFlow,
            check: (x) => x.load.status.join() === ON && x.typed.status.join() === OFF && x.typed.skip === 't' && x.typed.hash === ''
                && x.typedAgain.status.join() === ON && x.typedAgain.skip === null && x.typedAgain.hash === '' },
        { name: 'p GPC: signal text, click changes nothing, no requests', url: `${base}${POLICY}`, init: gpc, after: clickNoop,
            check: (x) => x.load.status.join() === SIGNAL && x.click.status.join() === SIGNAL && x.click.skip === null && x.hits === 0 },
        { name: 'q storage throws: cannot-be-saved text, no exception', url: `${base}${POLICY}`, init: blockStorage, after: clickNoop, ownErrorsOnly: true,
            check: (x) => x.load.status.join() === NOSAVE && x.click.status.join() === NOSAVE && x.click.skip === 'throws' && x.hits === 0 },
    ];
    const cases = [
        ...optOutCases,
        depthCase('g long article phone', LONG, phone, ['25', '50', '75', '100']),
        depthCase('g long article desktop', LONG, desktop, ['25', '50', '75', '100']),
        depthCase('h short article phone', SHORT, phone, ['100']),
        depthCase('h short article desktop', SHORT, desktop, ['100']),
        depthCase('i subskrybuj phone', '/subskrybuj/', phone, ['100']),
        depthCase('i subskrybuj desktop', '/subskrybuj/', desktop, ['100']),
        depthCase('i home phone', '/', phone, ['100']),
        depthCase('i home desktop', '/', desktop, ['100']),
        { ...depthCase('j GPC long article phone', LONG, phone, []), init: gpc, want: 0 },
        { ...depthCase('j DNT long article phone', LONG, phone, []), init: dnt, want: 0 },
        { ...depthCase('k no IntersectionObserver, long article phone', LONG, phone, []),
            init: () => { delete window.IntersectionObserver; } },
        // Depth events carry neither the referrer nor the query string; the
        // page view keeps both.
        { ...depthCase('l referrer and query, long article phone', LONG + '?utm_campaign=test', phone, ['25', '50', '75', '100']),
            // http: Chrome drops an https referrer on the way to http://flary.test.
            // p keeps the query here because the canonical link's host
            // (magazynflary.pl) is not flary.test, so count.js uses location.
            referer: 'http://example.org/from', rq: true },
        // Every observer batch delivered twice (entries already queued after
        // unobserve): each step must still count once.
        { ...depthCase('m doubled observer entries, long article phone', LONG, phone, ['25', '50', '75', '100']), dup: true,
            init: () => {
                const Real = window.IntersectionObserver;
                window.IntersectionObserver = function (cb, opts) { return new Real((es, o) => cb(es.concat(es), o), opts); };
            } },
        { name: 'a home', url: `${base}/`, want: 1 },
        { name: 'a article', url: `${base}${encodeURI(ARTICLE)}`, want: 1 },
        { name: 'a subskrybuj', url: `${base}/subskrybuj/`, want: 1 },
        { name: 'b GPC', url: `${base}/subskrybuj/`, init: gpc, want: 0 },
        { name: 'c DNT', url: `${base}/subskrybuj/`, init: dnt, want: 0 },
        { name: 'd no JS home', url: `${base}/`, js: false, want: 1 },
        { name: 'd no JS article', url: `${base}${encodeURI(ARTICLE)}`, js: false, want: 1 },
        { name: 'e localhost', url: `http://localhost:${PORT}/`, want: 0 },
        { name: 'f hidden then shown', url: `${base}/subskrybuj/`, init: hidden, after: showLater, want: 1 },
    ];
    let failed = 0;
    for (const c of cases) {
        const r = await run(browser, c);
        const depth = c.depth || [];
        if (c.check) {
            // Blocked storage: the theme script in baseof.html (not part of
            // the statistics) throws on every load; only errors from the
            // statistics bundle count here.
            const errs = c.ownErrorsOnly ? r.errors.filter((e) => /site-stats|count\.js|reading-depth/.test(e)
                || !/polityka-prywatnosci|subskrybuj/.test(e)) : r.errors;
            const ok = c.check(r.extra) && errs.length === 0 && r.leaked.length === 0
                && r.pending.length === 0 && r.dialogs.length === 0 && r.bundle === 200 && r.gcReady === 'function';
            if (!ok) failed++;
            console.log((ok ? 'PASS ' : 'FAIL ') + JSON.stringify(r));
            continue;
        }
        // The session event follows every page view the script sends; the
        // pixel (no JavaScript) sends none.
        const wantSessions = c.js === false ? 0 : c.want;
        let ok = r.views === c.want && r.seen === r.intercepted && r.intercepted === c.want + wantSessions + depth.length
            && r.sessions.length === wantSessions
            && (wantSessions === 0 || r.kinds.slice(0, 2).join() === 'view,session')
            && r.sessions.every((s) => s.p === 'session' && s.t === 'Sesja' && s.r === null && s.q === null)
            && (c.rq ? r.ps.every((p) => p === r.pathname + '?utm_campaign=test') : r.pathOk)
            && r.errors.length === 0 && r.leaked.length === 0 && r.pending.length === 0;
        if (c.js !== false) ok = ok && r.bundle === 200 && r.gcReady === 'function';
        if (c.after === showLater) ok = ok && r.extra.whileHidden === 0 && r.extra.afterShown === 2
            && r.extra.sessionsShown === 1 && r.extra.marksHidden === 0 && r.extra.marksShown === 1;
        if (c.after === scrollDepth) {
            const enc = new URL(c.url).pathname;   // percent-encoded, as location.pathname
            ok = ok && r.extra.final.join() === depth.join() && r.extra.firstPass.join() === depth.join()
                && r.extra.mismatches.length === 0 && r.extra.layout.same
                && r.events.every((e) => e.p === 'depth/' + e.p.split('/')[1] + enc
                    && /^Przeczytano (25|50|75|100)%: .+/.test(e.t))
                && r.extra.markers.length === (c.init && !c.dup ? 0 : (depth.length || 0));
        }
        if (c.rq) ok = ok && r.viewRQ.length === 1 && /^http:\/\/example\.org\//.test(r.viewRQ[0].r || '')
            && r.viewRQ[0].q === '?utm_campaign=test' && r.events.every((e) => e.r === null && e.q === null);
        ok = ok && r.dialogs.length === 0;
        if (!ok) failed++;
        console.log((ok ? 'PASS ' : 'FAIL ') + JSON.stringify(r));
    }
    await browser.close();
    server.close();
    console.log(failed ? `${failed} FAILED` : 'ALL PASS');
    process.exit(failed ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(2); });
