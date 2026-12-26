/* Nawa Engineering Enhancements (No voice-only posts)
 * 1. Pre-upload WebP image compression (saves 60-80% mobile data)
 * 2. Offline indicator + localStorage action queue (auto-flushes on reconnect)
 * 3. Topic Feed filter chips ("Clean Feed" client-side filter on Home)
 * 4. GitHub Releases update checker (Habibatash/nawa-releases, max once/24h)
 * 5. Smart Cache Manager helper (window.NawaEnhancements.clearCaches)
 */
(function () {
  'use strict';

  var QUEUE_KEY = 'nawa.offline.queue.v1';
  var UPDATE_CHECK_KEY = 'nawa.update.check.v1';
  var UPDATE_INTERVAL_MS = 24 * 60 * 60 * 1000;
  var RELEASE_API = 'https://api.github.com/repos/Habibatash/nawa-releases/releases/latest';
  var RELEASE_PAGE = 'https://github.com/Habibatash/nawa-releases/releases/latest';

  function lang() {
    var l = (document.documentElement.lang || 'ps').toLowerCase();
    return l === 'prs' ? 'fa' : (l === 'en' || l === 'fa' ? l : 'ps');
  }

  function pick(ps, fa, en) {
    var l = lang();
    return l === 'en' ? en : (l === 'fa' ? fa : ps);
  }

  function injectStyles() {
    if (document.getElementById('nawa-enh-style')) return;
    var css = [
      '.nawa-topic-bar{box-sizing:border-box;display:flex;align-items:center;gap:8px;width:100%;max-width:100%;min-width:0;overflow-x:auto;overflow-y:hidden;overscroll-behavior-x:contain;touch-action:pan-x;-webkit-overflow-scrolling:touch;padding:8px 12px;scrollbar-width:none;border-bottom:.5px solid var(--line,rgba(128,128,128,.2));position:relative;z-index:1;isolation:isolate;pointer-events:auto}',
      '.nawa-topic-bar::-webkit-scrollbar{display:none}',
      '.nawa-topic-chip{box-sizing:border-box;flex:0 0 auto;min-height:40px;min-width:40px;border:1px solid var(--line,rgba(128,128,128,.28));background:var(--surface,#fff);color:var(--text,#0f1419);border-radius:999px;padding:6px 13px;font-size:12.5px;font-weight:600;cursor:pointer;pointer-events:auto;touch-action:pan-x;}',
      ':root[data-theme="dark"] .nawa-topic-chip{background:rgba(22,24,28,.68);color:#e7e9ea}',
      '.nawa-topic-chip.on{background:#1d9bf0;color:#fff;border-color:#1d9bf0}',
      '.nawa-pill-banner{position:fixed;top:calc(env(safe-area-inset-top,0px) + 12px);left:16px;right:16px;z-index:9999;max-width:92vw;width:auto;margin-inline:auto;padding:9px 14px;border-radius:22px;background:var(--surface,#fff);color:var(--text,#0f1419);border:.8px solid var(--line,rgba(128,128,128,.2));box-shadow:0 4px 14px rgba(0,0,0,.12);font-size:13px;display:flex;align-items:center;justify-content:center;flex-wrap:wrap;gap:8px;text-align:center;}',
      ':root[data-theme="light"] .nawa-pill-banner{background:rgba(247,249,249,.82);color:#0f1419;border-color:rgba(15,20,25,.14)}',
      '.nawa-pill-banner a{color:#1d9bf0;font-weight:700;text-decoration:none;white-space:nowrap}'
    ].join('');
    var st = document.createElement('style');
    st.id = 'nawa-enh-style';
    st.textContent = css;
    document.head.appendChild(st);
  }

  function showPill(text, linkUrl, linkLabel, ttlMs) {
    var existing = document.getElementById('nawa-enh-pill');
    if (existing) existing.remove();
    var el = document.createElement('div');
    el.id = 'nawa-enh-pill';
    el.className = 'nawa-pill-banner';
    var span = document.createElement('span');
    span.textContent = text;
    el.appendChild(span);
    if (linkUrl && linkLabel && /^https:\/\//i.test(linkUrl)) {
      var a = document.createElement('a');
      a.href = linkUrl;
      a.target = '_blank';
      a.rel = 'noopener noreferrer';
      a.textContent = linkLabel;
      el.appendChild(a);
    }
    document.body.appendChild(el);
    if (ttlMs !== 0) {
      setTimeout(function () { if (el.parentNode) el.remove(); }, ttlMs || 4500);
    }
  }

  /* ---- 1. Pre-upload WebP Image Compression ---- */
  function shouldCompress(file) {
    return file && /^image\/(jpeg|png|jpg)$/i.test(file.type || '') && file.size > 250 * 1024;
  }

  function compressImageToWebP(file) {
    return new Promise(function (resolve) {
      if (!shouldCompress(file) || typeof DataTransfer === 'undefined') return resolve(file);
      var img = new Image();
      var objectUrl = URL.createObjectURL(file);
      img.onload = function () {
        URL.revokeObjectURL(objectUrl);
        try {
          var maxDim = 1600;
          var w = img.naturalWidth || img.width;
          var h = img.naturalHeight || img.height;
          if (!w || !h) return resolve(file);
          var scale = Math.min(1, maxDim / Math.max(w, h));
          var cw = Math.max(1, Math.round(w * scale));
          var ch = Math.max(1, Math.round(h * scale));
          var canvas = document.createElement('canvas');
          canvas.width = cw;
          canvas.height = ch;
          var ctx = canvas.getContext('2d');
          ctx.drawImage(img, 0, 0, cw, ch);
          canvas.toBlob(function (blob) {
            if (!blob || blob.size >= file.size) return resolve(file);
            var name = (file.name || 'image').replace(/\.[^.]+$/, '') + '.webp';
            resolve(new File([blob], name, { type: 'image/webp', lastModified: Date.now() }));
          }, 'image/webp', 0.82);
        } catch (_) {
          resolve(file);
        }
      };
      img.onerror = function () {
        URL.revokeObjectURL(objectUrl);
        resolve(file);
      };
      img.src = objectUrl;
    });
  }

  document.addEventListener('change', function (ev) {
    var input = ev.target;
    if (!input || input.tagName !== 'INPUT' || input.type !== 'file') return;
    if (!input.files || !input.files.length || input.dataset.nawaCompressed === '1') return;
    var files = Array.prototype.slice.call(input.files);
    if (!files.some(shouldCompress)) return;
    Promise.all(files.map(compressImageToWebP)).then(function (out) {
      try {
        var dt = new DataTransfer();
        out.forEach(function (f) { dt.items.add(f); });
        input.dataset.nawaCompressed = '1';
        input.files = dt.files;
        input.dispatchEvent(new Event('change', { bubbles: true }));
        setTimeout(function () { delete input.dataset.nawaCompressed; }, 50);
      } catch (_) {}
    });
  }, true);

  /* ---- 2. Offline Action Queue ---- */
  var offlineSyncHandler = null;
  var offlineFlushBusy = false;
  function readQueue() {
    try { return JSON.parse(localStorage.getItem(QUEUE_KEY) || '[]'); } catch (_) { return []; }
  }
  function writeQueue(q) {
    try { localStorage.setItem(QUEUE_KEY, JSON.stringify(q.slice(-50))); } catch (_) {}
  }
  function enqueue(item) {
    var q = readQueue();
    if (item && item.client_action_id &&
        q.some(function (existing) { return existing && existing.client_action_id === item.client_action_id; })) {
      return q.length;
    }
    q.push(Object.assign({ ts: Date.now() }, item || {}));
    writeQueue(q);
    return q.length;
  }
  function flushQueue() {
    if (!navigator.onLine || offlineFlushBusy) return;
    var q = readQueue();
    if (!q.length) return;
    var syncItems = q.filter(function (item) {
      return item && item.client_action_id && (item.type === 'like' || item.type === 'reply');
    });
    if (offlineSyncHandler && syncItems.length) {
      offlineFlushBusy = true;
      var batch = syncItems.slice(0, 50);
      Promise.resolve().then(function () {
        return offlineSyncHandler(batch);
      }).then(function (results) {
        var done = {};
        (Array.isArray(results) ? results : []).forEach(function (result) {
          if (result && result.client_action_id &&
              (result.status === 'done' || result.status === 'rejected')) {
            done[result.client_action_id] = true;
          }
        });
        var remaining = readQueue().filter(function (item) {
          return !item || !done[item.client_action_id];
        });
        writeQueue(remaining);
        if (Object.keys(done).length) {
          showPill(pick('آفلاین عملونه همغږي شول', 'عملیات آفلاین همگام شد', 'Offline actions synced'), null, null, 3000);
        }
      }).catch(function () {
        // Keep every unsuccessful action for the next online event.
      }).finally(function () {
        offlineFlushBusy = false;
      });
      return;
    }
    // Preserve the original URL-based queue format used by older releases.
    var legacy = q.filter(function (item) { return item && typeof item.url === 'string' && item.url.charAt(0) === '/'; });
    if (!legacy.length) return;
    var failed = [];
    Promise.all(legacy.map(function (item) {
      return fetch(item.url, {
        method: item.method || 'POST',
        headers: { 'Content-Type': 'application/json', 'X-Nawa-Client': 'web' },
        credentials: 'same-origin',
        body: item.body ? JSON.stringify(item.body) : undefined
      }).then(function (response) {
        if (!response.ok) failed.push(item);
      }).catch(function () { failed.push(item); });
    })).then(function () {
      var keep = readQueue().filter(function (item) {
        return !legacy.includes(item) || failed.includes(item);
      });
      writeQueue(keep);
      if (failed.length < legacy.length) {
        showPill(pick('آفلاین عملونه همغږي شول', 'عملیات آفلاین همگام شد', 'Offline actions synced'), null, null, 3000);
      }
    });
  }
  function configureOfflineSync(handler) {
    offlineSyncHandler = typeof handler === 'function' ? handler : null;
    flushQueue();
  }
  function pendingOfflineCount() { return readQueue().length; }

  window.addEventListener('offline', function () {
    showPill(pick('انټرنېټ بند دی — آفلاین حالت فعال شو', 'اینترنت قطع است — حالت آفلاین فعال شد', 'Offline — actions will sync later'), null, null, 4500);
  });
  window.addEventListener('online', function () {
    showPill(pick('انټرنېټ بېرته وصل شو', 'اینترنت دوباره وصل شد', 'Back online'), null, null, 2500);
    flushQueue();
  });

  /* ---- 3. Clean Topic Feed Filter Chips ---- */
  var TOPICS = [
    { id: 'all', ps: 'ټول', fa: 'همه', en: 'All', re: null },
    { id: 'news', ps: 'خبرونه', fa: 'خبرها', en: 'News', re: /خبر|تازه|راپور|افغانستان|news|report|breaking/i },
    { id: 'tech', ps: 'ټیکنالوژي', fa: 'فناوری', en: 'Tech', re: /ټکنالو|ټیکنالو|اپ|کوډ|انډرایډ|tech|ai|app|code|flutter|android/i },
    { id: 'edu', ps: 'زده‌کړه', fa: 'آموزش', en: 'Learning', re: /زده|پوهنتون|درس|کتاب|قرآن|study|learn|book|course/i },
    { id: 'lit', ps: 'شعر او ادب', fa: 'شعر و ادب', en: 'Literature', re: /شعر|ادب|غزل|بیت|لیکنه|poem|poetry|story/i },
    { id: 'sport', ps: 'لوبې', fa: 'ورزش', en: 'Sports', re: /لوبه|لوبې|کرکټ|فوټبال|cricket|football|sport/i }
  ];
  var activeTopic = 'all';

  function applyTopicFilter() {
    var topic = TOPICS.find(function (t) { return t.id === activeTopic; }) || TOPICS[0];
    document.querySelectorAll('article.post').forEach(function (card) {
      if (!topic.re) { card.style.display = ''; return; }
      var txt = card.textContent || '';
      card.style.display = topic.re.test(txt) ? '' : 'none';
    });
  }

  function mountTopicBar() {
    var view = document.body.getAttribute('data-view');
    var bar = document.getElementById('nawa-topic-bar');
    if (view !== 'home') { if (bar) bar.remove(); return; }
    var main = document.querySelector('main');
    if (!main || !main.querySelector('article.post')) return;
    if (bar) {
      bar.querySelectorAll('.nawa-topic-chip').forEach(function (button) {
        var existingTopic = TOPICS.find(function (topic) { return topic.id === button.dataset.topicId; });
        if (existingTopic) {
          var nextLabel = pick(existingTopic.ps, existingTopic.fa, existingTopic.en);
          if (button.textContent !== nextLabel) button.textContent = nextLabel;
        }
      });
      applyTopicFilter();
      return;
    }
    bar = document.createElement('div');
    bar.id = 'nawa-topic-bar';
    bar.className = 'nawa-topic-bar';
    TOPICS.forEach(function (topic) {
      var b = document.createElement('button');
      b.type = 'button';
      b.className = 'nawa-topic-chip' + (topic.id === activeTopic ? ' on' : '');
      b.dataset.topicId = topic.id;
      b.textContent = pick(topic.ps, topic.fa, topic.en);
      b.addEventListener('click', function () {
        activeTopic = topic.id;
        bar.querySelectorAll('.nawa-topic-chip').forEach(function (x) { x.classList.remove('on'); });
        b.classList.add('on');
        applyTopicFilter();
      });
      bar.appendChild(b);
    });
    var firstPost = main.querySelector('article.post');
    if (firstPost && firstPost.parentNode) {
      firstPost.parentNode.insertBefore(bar, firstPost);
    }
    applyTopicFilter();
  }

  /* ---- 4. GitHub Releases Update Checker (once per 24h) ---- */
  function checkForAppUpdate() {
    try {
      var last = Number(localStorage.getItem(UPDATE_CHECK_KEY) || '0');
      if (Date.now() - last < UPDATE_INTERVAL_MS) return;
      localStorage.setItem(UPDATE_CHECK_KEY, String(Date.now()));
    } catch (_) {}
    if (!navigator.onLine) return;
    fetch(RELEASE_API, { headers: { Accept: 'application/vnd.github+json' } })
      .then(function (r) { return r.ok ? r.json() : null; })
      .then(function (data) {
        if (!data || !data.tag_name) return;
        var seen = '';
        try { seen = localStorage.getItem('nawa.update.seen') || ''; } catch (_) {}
        if (seen === data.tag_name) return;
        try { localStorage.setItem('nawa.update.seen', data.tag_name); } catch (_) {}
        var url = /^https:\/\/github\.com\//i.test(data.html_url || '') ? data.html_url : RELEASE_PAGE;
        showPill(
          pick('د نوا نوې نسخه: ' + data.tag_name, 'نسخه جدید نوا: ' + data.tag_name, 'New Nawa ' + data.tag_name),
          url,
          pick('ډاونلوډ', 'دانلود', 'Get APK'),
          8000
        );
      })
      .catch(function () {});
  }

  /* ---- 5. Smart Cache Manager ---- */
  function clearCaches() {
    var tasks = [];
    if (window.caches && caches.keys) {
      tasks.push(caches.keys().then(function (keys) {
        return Promise.all(keys.map(function (k) { return caches.delete(k); }));
      }));
    }
    return Promise.all(tasks).then(function () {
      showPill(pick('د اپ کیش پاک شو', 'حافظه موقت پاک شد', 'App cache cleared'), null, null, 3000);
      return true;
    });
  }

  window.NawaEnhancements = {
    enqueueOfflineAction: enqueue,
    flushOfflineQueue: flushQueue,
    configureOfflineSync: configureOfflineSync,
    pendingOfflineCount: pendingOfflineCount,
    clearCaches: clearCaches,
    compressImageToWebP: compressImageToWebP,
    checkForAppUpdate: checkForAppUpdate
  };

  function boot() {
    injectStyles();
    mountTopicBar();
    var obs = new MutationObserver(function () { mountTopicBar(); });
    // View and locale changes are sufficient; observing every subtree mutation
    // caused topic-bar work on every feed, notification, and composer update.
    obs.observe(document.body, { attributes: true, attributeFilter: ['data-view'] });
    obs.observe(document.documentElement, { attributes: true, attributeFilter: ['lang', 'dir'] });
    window.addEventListener('nawa:languagechange', mountTopicBar);
    setTimeout(checkForAppUpdate, 4500);
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', boot);
  } else {
    boot();
  }
})();

/* Community Exchange and Fading Posts */
(function () {
  'use strict';
  var TYPES = [['need', 'مرسته غواړم', 'کمک می‌خواهم', 'Need help'], ['offer', 'مرسته کولای شم', 'کمک می‌کنم', 'Can help'], ['service', 'خدمت', 'خدمت', 'Service'], ['opportunity', 'فرصت', 'فرصت', 'Opportunity'], ['lostfound', 'ورک او موندل شوي', 'گمشده و پیدا', 'Lost & found'], ['announce', 'اعلان', 'اعلان', 'Announcement']];
  var STATES = [['open', 'پرانیستی', 'باز', 'Open'], ['matched', 'وصل شوی', 'وصل‌شده', 'Matched'], ['resolved', 'حل شوی', 'حل‌شده', 'Resolved']];
  var places = {};
  function L(ps, fa, en) { return nawaL(ps, fa, en); }
  function name(list, key) { var x = list.filter(function (i) { return i[0] === key; })[0]; return x ? L(x[1], x[2], x[3]) : key; }
  function place(k) { return activeI18nLanguage() === 'en' ? k : places[k] || k; }
  function fail(e) { alert('⚠ ' + e.message); }
  function el(root, tag, text, click) { var e = document.createElement(tag); e.textContent = text || ''; e.dir = 'auto'; if (click) { e.type = 'button'; e.className = 'fol'; e.onclick = click; } root.appendChild(e); return e; }
  function select(root, items) { var s = el(root, 'select'); s.className = 'set-select'; items.forEach(function (i) { s.add(new Option(i[1], i[0])); }); return s; }
  function post(route, data, done) { call(route, null, data).then(done).catch(fail); }
  function fading(root) {
    call('fadeGet').then(function (r) {
      root.textContent = '';
      el(root, 'p', L('یوازې تاسو به پټ پوسټونه وینئ. پخوانۍ سکرین‌شاټونه او شریک شوې کاپۍ پاتې کېږي.', 'پست‌های پنهان را فقط شما می‌بینید. اسکرین‌شات‌ها و کاپی‌های قبلی باقی می‌مانند.', 'Only you will see hidden posts. Screenshots and earlier shares still exist.'));
      [0, 7, 30].forEach(function (d) { el(root, 'button', (Number(r.fade.days) === d ? '✓ ' : '') + (d ? d + ' ' + L('ورځې وروسته', 'روز بعد', 'days') : L('بند', 'خاموش', 'Off')), function () { post('fadeSet', { days: d }, function () { fading(root); }); }); });
      var hidden = Number(r.fade.hide_before) > 0;
      el(root, 'button', hidden ? L('پخواني پوسټونه بیا ښکاره کړئ', 'نمایش دوبارهٔ پست‌های قدیمی', 'Show old posts again') : L('اوسني ټول پوسټونه پټ کړئ', 'پنهان‌کردن همهٔ پست‌های فعلی', 'Hide all my current posts'), function () {
        if (hidden || confirm(L('ډاډه یاست؟', 'مطمئن هستید؟', 'Are you sure?'))) post('fadeSet', { hide_old: hidden ? 0 : 1 }, function () { fading(root); });
      });
    }).catch(fail);
  }
  function exchange(root, type, before) {
    call('exList', { type: type || '', before: before || '' }).then(function (r) {
      places = r.places;
      if (!before) {
        root.textContent = '';
        var filter = select(root, [['', L('ټول', 'همه', 'All')]].concat(TYPES.map(function (t) { return [t[0], name(TYPES, t[0])]; })));
        filter.value = type || '';
        filter.onchange = function () { exchange(root, filter.value); };
        var kind = select(root, TYPES.map(function (t) { return [t[0], name(TYPES, t[0])]; }));
        var where = select(root, Object.keys(places).map(function (k) { return [k, place(k)]; }));
        var days = select(root, [['30', '30'], ['14', '14'], ['7', '7']]);
        var title = el(root, 'input');
        title.placeholder = L('سرلیک', 'عنوان', 'Title');
        var body = el(root, 'textarea');
        body.placeholder = L('تفصیل (د کور پته مه لیکئ)', 'جزئیات (آدرس خانه ننویسید)', 'Details (no home address)');
        el(root, 'button', L('خپور کړئ', 'نشر', 'Publish'), function () { post('exCreate', { type: kind.value, place: where.value, days: Number(days.value), title: title.value, body: body.value }, function () { exchange(root, type); }); });
        if (!r.cards.length) el(root, 'p', L('لا کارت نشته.', 'هنوز کارتی نیست.', 'No cards yet.'));
      }
      r.cards.forEach(function (c) {
        var card = el(root, 'section');
        card.className = 'card';
        el(card, 'b', c.title);
        el(card, 'p', c.body);
        el(card, 'small', name(TYPES, c.type) + ' · ' + place(c.place) + ' · ' + name(STATES, c.status) + ' · @' + c.handle);
        if (c.own) STATES.forEach(function (x) { el(card, 'button', name(STATES, x[0]), function () { post('exStatus', { id: c.id, status: x[0] }, function () { exchange(root, type); }); }); });
        else el(card, 'button', L('راپور', 'گزارش', 'Report'), function () { post('exReport', { id: c.id }, function () { alert(L('راپور ولېږل شو', 'گزارش ارسال شد', 'Reported')); }); });
        if (c.own) el(card, 'button', L('ړنګول', 'حذف', 'Delete'), function () { post('exDelete', { id: c.id }, function () { card.remove(); }); });
      });
      if (r.more) { var m = el(root, 'button', L('نور', 'بیشتر', 'More'), function () { m.remove(); exchange(root, type, r.cards[r.cards.length - 1].id); }); }
    }).catch(fail);
  }
  function mountExchangeRoot() {
    var root = document.getElementById('nx-root');
    if (!root || root.dataset.ready) return;
    root.dataset.ready = '1';
    (root.dataset.tab === 'fading' ? fading : exchange)(root);
  }
  mountExchangeRoot();
  // The app replaces #main when navigating; no need to watch the full document.
  var exchangeHost = document.getElementById('main') || document.body;
  new MutationObserver(mountExchangeRoot).observe(exchangeHost, { childList: true });
})();
