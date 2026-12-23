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
      '.nawa-topic-bar{display:flex;gap:8px;overflow-x:auto;padding:8px 12px;scrollbar-width:none;border-bottom:.5px solid var(--line,rgba(128,128,128,.2));}',
      '.nawa-topic-bar::-webkit-scrollbar{display:none}',
      '.nawa-topic-chip{flex:0 0 auto;border:1px solid var(--line,rgba(128,128,128,.28));background:rgba(255,255,255,.55);color:var(--ink,#0f1419);border-radius:999px;padding:5px 12px;font-size:12.5px;font-weight:600;cursor:pointer;-webkit-backdrop-filter:blur(12px);backdrop-filter:blur(12px);}',
      ':root[data-theme="dark"] .nawa-topic-chip{background:rgba(22,24,28,.68);color:#e7e9ea}',
      '.nawa-topic-chip.on{background:#1d9bf0;color:#fff;border-color:#1d9bf0}',
      '.nawa-pill-banner{position:fixed;top:10px;left:50%;transform:translateX(-50%);z-index:9999;max-width:min(280px,calc(100vw - 24px));width:max-content;padding:9px 14px;border-radius:22px;background:rgba(38,42,47,.78);color:#fff;border:.8px solid rgba(255,255,255,.16);-webkit-backdrop-filter:blur(16px);backdrop-filter:blur(16px);box-shadow:0 8px 24px rgba(0,0,0,.28);font-size:13px;display:flex;align-items:center;gap:8px;text-align:center;}',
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
        headers: { 'Content-Type': 'application/json' },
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
    if (bar) { applyTopicFilter(); return; }
    bar = document.createElement('div');
    bar.id = 'nawa-topic-bar';
    bar.className = 'nawa-topic-bar';
    TOPICS.forEach(function (topic) {
      var b = document.createElement('button');
      b.type = 'button';
      b.className = 'nawa-topic-chip' + (topic.id === activeTopic ? ' on' : '');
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
    obs.observe(document.body, { childList: true, subtree: true, attributes: true, attributeFilter: ['data-view'] });
    setTimeout(checkForAppUpdate, 4500);
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', boot);
  } else {
    boot();
  }
})();
