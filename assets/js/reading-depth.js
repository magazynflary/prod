// Site statistics on top of GoatCounter's count.js, which runs before this
// file in the same bundle and is told not to count by itself (no_onload).
(function () {
    'use strict';

    var signal = navigator.globalPrivacyControl === true || navigator.doNotTrack === '1';

    // Opt-out: a link to #toggle-site-stats (in the privacy policy) switches
    // counting off and on in this browser through localStorage.skipgc = 't',
    // the key count.js's filter() checks before every hit. Its own
    // #toggle-goatcounter works only at page load and with alert(), so the
    // link uses another name. A click toggles once and adds no history entry;
    // opening the page with the hash, or typing it, toggles once and clears
    // the hash. A status line after the paragraph holding the link shows the
    // current state on every load.
    var TOGGLE = '#toggle-site-stats';
    var links = document.querySelectorAll('a[href="' + TOGGLE + '"]');
    var statuses = [];

    function skipped() {   // true, false, or null when storage is blocked
        try { return window.localStorage.getItem('skipgc') === 't'; } catch (e) { return null; }
    }

    function showStatus(saved) {
        var skip = skipped();
        var text = signal
            ? 'Twoja przeglądarka wysyła sygnał Global Privacy Control lub Do Not Track – nasz licznik nie liczy Twoich wizyt.'
            : (skip === null || saved === false)
                ? 'Tego ustawienia nie da się zapisać w tej przeglądarce.'
                : 'Nasz licznik w tej przeglądarce: ' + (skip ? 'wyłączony.' : 'włączony.');
        statuses.forEach(function (s) { s.textContent = (s.nodeName === 'SPAN' ? ' ' : '') + text; });
    }

    function toggle() {
        if (signal) return showStatus();
        var skip = skipped();
        var saved = false;
        if (skip !== null) {
            try {
                if (skip) window.localStorage.removeItem('skipgc');
                else window.localStorage.setItem('skipgc', 't');
                saved = true;
            } catch (e) { /* e.g. storage full or read-only */ }
        }
        showStatus(saved);
    }

    function clearHash() {
        if (window.history && history.replaceState) history.replaceState(history.state, '', location.pathname + location.search);
    }

    Array.prototype.forEach.call(links, function (a) {
        var block = a.parentNode && a.parentNode.nodeName === 'P' ? a.parentNode : null;
        var s = document.createElement(block ? 'p' : 'span');
        s.setAttribute('role', 'status');
        if (block) block.parentNode.insertBefore(s, block.nextSibling);
        else a.parentNode.insertBefore(s, a.nextSibling);
        statuses.push(s);
        a.addEventListener('click', function (e) {
            e.preventDefault();
            toggle();
        });
    });
    if (location.hash === TOGGLE) {
        toggle();
        clearHash();
    } else {
        showStatus();
    }
    window.addEventListener('hashchange', function () {
        if (location.hash !== TOGGLE) return;
        toggle();
        clearHash();
    });

    // Global Privacy Control or Do Not Track: send nothing at all.
    if (signal) return;

    var gc = window.goatcounter;
    if (!gc || typeof gc.count !== 'function') return;

    // count.js's filter() throws where localStorage itself throws (storage
    // blocked); nothing is sent then, and the page shows no error.
    function send(vars) {
        try { gc.count(vars); } catch (e) { /* not counted */ }
    }

    // An event sends no referrer and no query string: the page view already
    // carries them, and the dashboard would count them again per event.
    // count.js takes the query string from location.search with no option to
    // leave it out; an empty value is not sent at all. Page views keep it.
    var getData = gc.get_data;
    gc.get_data = function (vars) {
        var data = getData(vars);
        if (vars && vars.event) data.q = '';
        return data;
    };

    // The page view, once the page is visible: a tab opened in the background
    // or a page the browser prerenders counts only when it is shown (what
    // count.js does when it counts by itself).
    function whenVisible(f) {
        if (!('visibilityState' in document) || document.visibilityState === 'visible') {
            f();
            return;
        }
        document.addEventListener('visibilitychange', function onChange() {
            if (document.visibilityState !== 'visible') return;
            document.removeEventListener('visibilitychange', onChange);
            f();
        });
    }

    // Reading depth: an event when the reader reaches 25/50/75/100 % of the
    // [data-depth] box (its value lists the steps), or the end of main on
    // pages without one; each step once per page load. Empty 1 px markers,
    // placed in % of the box (position: relative in style.css), are watched
    // by one IntersectionObserver; 100 sits at the bottom edge, so it fires
    // once the last line is on screen. Without IntersectionObserver no depth.
    function countDepth() {
        if (!('IntersectionObserver' in window)) return;
        var box = document.querySelector('[data-depth]');
        var steps = box ? box.getAttribute('data-depth').split(',') : ['100'];
        box = box || document.querySelector('main');
        if (!box) return;

        var counted = {};
        var observer = new IntersectionObserver(function (entries) {
            entries.forEach(function (entry) {
                var n = entry.target.getAttribute('data-depth-step');
                // unobserve() leaves entries already queued in this batch.
                if (!entry.isIntersecting || counted[n]) return;
                counted[n] = true;
                observer.unobserve(entry.target);
                send({
                    path: 'depth/' + n + location.pathname,
                    title: 'Przeczytano ' + n + '%: ' + document.title,
                    referrer: '',
                    event: true
                });
            });
        });
        steps.forEach(function (step) {
            var n = parseInt(step, 10);
            if (!(n > 0 && n <= 100)) return;
            var marker = document.createElement('span');
            marker.setAttribute('aria-hidden', 'true');
            marker.setAttribute('data-depth-step', n);
            marker.style.cssText = 'position:absolute;' + (n === 100 ? 'bottom:0' : 'top:' + n + '%')
                + ';left:0;width:1px;height:1px;pointer-events:none';
            // First in the box, so that no :last-child rule changes.
            box.insertBefore(marker, box.firstChild);
            observer.observe(marker);
        });
    }

    // Sessions: GoatCounter counts each (session, path) pair once, the session
    // being the visitor's IP and browser for up to 8 hours, so one constant
    // path sent with every page view counts sessions. Nothing is stored in
    // the browser and nothing beyond the page view is sent.
    whenVisible(function () {
        send();
        send({ path: 'session', title: 'Sesja', referrer: '', event: true });
        countDepth();
    });
})();
