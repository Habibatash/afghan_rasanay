import { chromium } from 'playwright';
import { spawn } from 'node:child_process';
import { setTimeout as delay } from 'node:timers/promises';

const port = 8765;
const server = spawn('python3', ['-m', 'http.server', String(port), '--bind', '127.0.0.1'], {
  stdio: 'ignore',
  detached: true
});
const browser = await chromium.launch({ headless: true });
const failures = [];
try {
  let ready = false;
  for (let attempt = 0; attempt < 40; attempt += 1) {
    try {
      const response = await fetch('http://127.0.0.1:' + port + '/index.html');
      ready = response.ok;
      if (ready) break;
    } catch {}
    await delay(250);
  }
  if (!ready) throw new Error('Static test server did not start.');

  for (const language of ['ps', 'fa', 'en']) {
    for (const width of [360, 390, 420, 768, 1280, 1440]) {
      console.log('Starting browser case:', language, width);
      const page = await browser.newPage({
        viewport: { width, height: 900 },
        serviceWorkers: 'block'
      });
      page.setDefaultTimeout(5000);
      page.setDefaultNavigationTimeout(15000);
      page.on('pageerror', error => failures.push({
        language, width, reason: 'browser JavaScript error',
        message: error.message, stack: error.stack
      }));
      await page.route('https://cdn.jsdelivr.net/**', route => route.abort());
      await page.route('https://fonts.googleapis.com/**', route => route.abort());
      await page.route('https://fonts.gstatic.com/**', route => route.abort());
      const profileApiStatuses = [];
      await page.route('**/api.php**', async route => {
        const url = new URL(route.request().url());
        const action = url.searchParams.get('r');
        if (action === 'profile') {
          const handle = String(url.searchParams.get('h') || 'other_user').toLowerCase();
          const status = /^[a-z0-9_]{3,20}$/.test(handle) ? 200 : 404;
          profileApiStatuses.push(status);
          return route.fulfill({
            status,
            contentType: 'application/json',
            body: JSON.stringify({
              user: { id: 'profile-' + handle, h: handle, n: 'Profile ' + handle, bio: 'Profile smoke fixture', avatar: '', cover: '', verified_tier: 'none', organization_account: 0, organization_tier: 'none', organization_affiliates: [] },
              counts: { posts: 0, followers: 2, following: 1, active_followers_24h: 0 },
              isMe: false, following: false, requested: false, locked: false, posts: []
            })
          });
        }
        if (action === 'profileTab') {
          return route.fulfill({ status: 200, contentType: 'application/json', body: JSON.stringify({ items: [] }) });
        }
        return route.fulfill({ status: 200, contentType: 'application/json', body: '{}' });
      });
      await page.goto('http://127.0.0.1:' + port + '/index.html', { waitUntil: 'domcontentloaded', timeout: 15000 });
      await page.waitForTimeout(300);
      await page.evaluate(({ language }) => {
        const root = document.documentElement;
        root.lang = language;
        root.dir = language === 'en' ? 'ltr' : 'rtl';
        document.body.dataset.auth = '0';
        document.body.dataset.view = 'home';
        const main = document.querySelector('#main');
        const storyItems = Array.from({ length: 8 }, (_, i) =>
          '<div class="st"><div class="ring"><span class="av">N</span></div><span>Story ' + i + '</span></div>'
        ).join('');
        main.innerHTML =
          '<header class="top"><div class="mob"><div class="logo">Nawa</div><button class="more-dots">⋯</button></div>' +
          '<div class="hd">Nawa</div><div class="tabs"><button class="on">For You</button><button>Following</button></div></header>' +
          '<div class="stories">' + storyItems + '</div>' +
          '<section class="compose"><span class="av">N</span><div class="compose-box"><textarea placeholder="Write a post"></textarea><div class="row"><button class="btn">Post</button></div></div></section>' +
          '<div id="feed-list"><article class="post" data-id="fixture-1"><div class="post-main"><span class="av">N</span><div class="body">' +
          '<div class="post-top"><div class="who"><b>Nawa News</b><small>@nawa_news</small></div><button class="more-dots" aria-label="More">⋯</button></div>' +
          '<p class="txt">Responsive fixture with long URL https://example.test/' + 'long-segment-'.repeat(24) + '</p>' +
          '<a class="link-preview-card" href="#"><img src="assets/icon-192.png" alt=""><div class="link-preview-copy"><strong>Link preview</strong><small>example.test</small></div></a>' +
          '<div class="quote-video-wrap"><video class="quoted-video" controls></video></div>' +
          '<div class="acts"><button class="comment" aria-label="Comment">◯ 12</button><button class="rt" aria-label="Repost">↻ 8</button><button class="like" aria-label="Like">♡ 24</button><span class="views-stat">◉ 100</span><button class="bm" aria-label="Bookmark">▣</button><button class="share" aria-label="Share">↗</button></div>' +
          '</div></div></article><article class="post"><p class="txt">Second post fixture</p></article></div>';
        document.querySelector('#bar').innerHTML =
          '<a href="#">⌂</a><a href="#">⌕</a><a href="#">▶</a><a href="#">♧</a><a href="#">✉</a>';
      }, { language });

      await page.waitForSelector('#nawa-topic-bar .nawa-topic-chip', { timeout: 5000 });
      await page.waitForTimeout(60);
      const dimensions = await page.evaluate(() => ({
        viewport: window.innerWidth,
        htmlClient: document.documentElement.clientWidth,
        htmlScroll: document.documentElement.scrollWidth,
        bodyClient: document.body.clientWidth,
        bodyScroll: document.body.scrollWidth,
        appWidth: document.querySelector('.app').getBoundingClientRect().width,
        mainWidth: document.querySelector('main').getBoundingClientRect().width
      }));
      if (dimensions.htmlScroll > dimensions.htmlClient || dimensions.bodyScroll > dimensions.bodyClient) {
        failures.push({ language, width, reason: 'page-level horizontal overflow', dimensions });
      }

      const expected = language === 'ps'
        ? ['ټول', 'خبرونه']
        : language === 'fa' ? ['همه', 'خبرها'] : ['All', 'News'];
      const labels = await page.locator('#nawa-topic-bar .nawa-topic-chip').allTextContents();
      if (labels[0] !== expected[0] || labels[1] !== expected[1]) {
        failures.push({ language, width, reason: 'topic labels not localized', labels, expected });
      }

      const hitTargets = [];
      const targets = [
        ...(await page.locator('.nawa-topic-chip').all()),
        ...(await page.locator('.acts button, .acts .views-stat').all())
      ];
      for (const node of targets) {
        await node.evaluate(element => {
          const isTopic = element.classList.contains('nawa-topic-chip');
          element.scrollIntoView({
            block: isTopic ? 'nearest' : 'center',
            inline: isTopic ? 'center' : 'nearest',
            behavior: 'instant'
          });
        });
        const target = await node.evaluate(element => {
          const box = element.getBoundingClientRect();
          const x = box.left + box.width / 2;
          const y = box.top + box.height / 2;
          const hit = document.elementFromPoint(x, y);
          return {
            label: (element.getAttribute('aria-label') || element.textContent || '').trim(),
            height: box.height,
            width: box.width,
            inViewport: box.right > 0 && box.left < window.innerWidth && box.bottom > 0 && box.top < window.innerHeight,
            receivesHit: !!hit && (hit === element || element.contains(hit)),
            topElement: hit ? {
              tag: hit.tagName,
              id: hit.id || '',
              className: typeof hit.className === 'string' ? hit.className : ''
            } : null
          };
        });
        hitTargets.push(target);
        if (target.height < 36 || !target.inViewport || !target.receivesHit) {
          failures.push({ language, width, reason: 'control hit target is too small, offscreen after its own scroller adjustment, or covered', target });
        }
      }
      const actionLayout = await page.locator('.acts').evaluate(element => ({
        width: element.getBoundingClientRect().width,
        scrollWidth: element.scrollWidth,
        clientWidth: element.clientWidth,
        parentWidth: element.parentElement.getBoundingClientRect().width
      }));
      if (actionLayout.width > actionLayout.parentWidth + 1 || actionLayout.scrollWidth > actionLayout.clientWidth + 1) {
        failures.push({ language, width, reason: 'post action row exceeds its own content width', actionLayout });
      }
      const pageDimensionsAfterInnerScroll = await page.evaluate(() => ({
        htmlClient: document.documentElement.clientWidth,
        htmlScroll: document.documentElement.scrollWidth,
        bodyClient: document.body.clientWidth,
        bodyScroll: document.body.scrollWidth
      }));
      if (pageDimensionsAfterInnerScroll.htmlScroll > pageDimensionsAfterInnerScroll.htmlClient || pageDimensionsAfterInnerScroll.bodyScroll > pageDimensionsAfterInnerScroll.bodyClient) {
        failures.push({ language, width, reason: 'scrolling a contained row caused page-level horizontal overflow', pageDimensionsAfterInnerScroll });
      }
      await page.locator('#nawa-topic-bar .nawa-topic-chip').nth(1).click();
      const topicApplied = await page.locator('#nawa-topic-bar .nawa-topic-chip').nth(1).evaluate(node => node.classList.contains('on'));
      if (!topicApplied) failures.push({ language, width, reason: 'topic chip click did not activate' });

      await page.evaluate(async () => {
        S.me = null;
        S.signup = false;
        S.signupStep = null;
        S.authMethod = '';
        S.err = '';
        S.addingAccount = false;
        S.view = 'login';
        await render();
      });
      await page.waitForSelector('.auth-chooser', { timeout: 5000 });
      const authCount = await page.locator('.auth-choice').count();
      if (authCount !== 2) failures.push({ language, width, reason: 'auth must show Email and Username choices only', authCount });
      const authChoiceText = await page.locator('.auth-choice').allTextContents();
      if (authChoiceText.some(text => /google|phone|whatsapp/i.test(text))) {
        failures.push({ language, width, reason: 'unsupported Google/phone placeholder appeared', authChoiceText });
      }
      await page.locator('.auth-choice[data-method="email"]').click();
      await page.waitForSelector('form.auth input[name="h"]');
      const emailType = await page.locator('form.auth input[name="h"]').getAttribute('type');
      if (emailType !== 'email') failures.push({ language, width, reason: 'email path does not use email input', emailType });
      await page.locator('[data-act="auth-options"]').click();
      await page.locator('.auth-choice[data-method="username"]').click();
      const usernameType = await page.locator('form.auth input[name="h"]').getAttribute('type');
      if (usernameType !== 'text') failures.push({ language, width, reason: 'username path does not use text input', usernameType });
      const legalLinks = await page.locator('form.auth .auth-footer a').evaluateAll(nodes => nodes.map(node => node.href));
      if (!legalLinks.length || legalLinks.some(url => new URL(url).searchParams.get('lang') !== language)) {
        failures.push({ language, width, reason: 'auth legal links do not match active language', legalLinks });
      }
      await page.locator('[data-act="mode"]').click();
      await page.waitForSelector('form.auth input[name="email"]');
      const signupTerms = await page.locator('form.auth .auth-footer a').evaluateAll(nodes => nodes.map(node => node.href));
      if (!signupTerms.length || signupTerms.some(url => new URL(url).searchParams.get('lang') !== language)) {
        failures.push({ language, width, reason: 'signup legal links do not match active language', signupTerms });
      }

      await page.evaluate(() => {
        // Use a guest-authenticated fixture: the app intentionally redirects
        // unauthenticated private routes to login before rendering profiles.
        S.me = { id: 'smoke-me', h: 'smoke_me', n: 'Smoke Test', termsAccepted: true };
        S.prof = null;
        S.view = 'home';
        document.querySelector('#main').innerHTML =
          '<button type="button" data-act="user" data-h="Other_User">Open profile</button>';
      });
      await page.locator('[data-act="user"][data-h="Other_User"]').click();
      await page.waitForTimeout(700);
      const clickDebug = await page.evaluate(() => ({
        view: S.view,
        handle: S.prof,
        sessionHandle: S.me && S.me.h,
        hash: location.hash,
        bodyView: document.body.dataset.view,
        profileHead: !!document.querySelector('.profile-head'),
        mainText: (document.querySelector('#main')?.innerText || '').slice(0, 240),
        mainHtml: (document.querySelector('#main')?.innerHTML || '').slice(0, 500)
      }));
      let profileText = '';
      if (clickDebug.profileHead) {
        profileText = await page.locator('.profile-head').innerText();
        if (!profileText.includes('@other_user')) {
          failures.push({ language, width, reason: 'clicking another user handle opened the wrong profile', profileText, clickDebug });
        }
        await page.locator('.profile-head .av[data-act="user"]').click();
        await page.waitForTimeout(500);
      } else {
        failures.push({ language, width, reason: 'clicking another user handle did not render the profile', clickDebug, profileApiStatuses: profileApiStatuses.slice() });
      }
      await page.evaluate(() => {
        history.replaceState({ arPage: 'profile' }, '', '#profile-Second_User');
        route();
      });
      await page.waitForTimeout(500);
      const hashDebug = await page.evaluate(() => ({
        view: S.view, handle: S.prof, hash: location.hash,
        profileHead: !!document.querySelector('.profile-head')
      }));
      if (hashDebug.handle !== 'second_user' || !hashDebug.profileHead) {
        failures.push({ language, width, reason: 'direct #profile-handle did not render the requested profile', hashDebug });
      }
      await page.evaluate(() => {
        history.replaceState({}, '', '/Third_User');
        route();
      });
      await page.waitForTimeout(500);
      const pathDebug = await page.evaluate(() => ({
        view: S.view, handle: S.prof, hash: location.hash,
        profileHead: !!document.querySelector('.profile-head')
      }));
      if (pathDebug.handle !== 'third_user' || !pathDebug.profileHead) {
        failures.push({ language, width, reason: 'direct /handle did not render the requested profile', pathDebug });
      }
      if (!profileApiStatuses.length || profileApiStatuses.some(status => status !== 200)) {
        failures.push({ language, width, reason: 'valid user profile requests did not return HTTP 200', profileApiStatuses });
      }

      console.log(JSON.stringify({ language, width, dimensions, topicLabels: labels, hitTargets }));
      await page.close();
    }
  }
} finally {
  await browser.close();
  try { process.kill(-server.pid, 'SIGTERM'); } catch {}
}
if (failures.length) {
  console.error(JSON.stringify(failures, null, 2));
  process.exitCode = 1;
} else {
  console.log('PASS: ps/fa/en and 390px/1280px; no page-level horizontal overflow; all chips/actions are visible and tappable after only their own row is scrolled.');
}
