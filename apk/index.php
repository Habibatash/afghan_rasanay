<?php
$apkUrl = 'https://github.com/Habibatash/nawa-releases/releases/latest/download/Nawa.apk';
$releasesUrl = 'https://github.com/Habibatash/nawa-releases/releases/latest';

header('Cache-Control: no-store, no-cache, must-revalidate, max-age=0');
header('Pragma: no-cache');
header('Location: ' . $apkUrl, true, 302);
?>
<!doctype html>
<html lang="ps" dir="rtl">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <meta http-equiv="refresh" content="1;url=<?php echo htmlspecialchars($apkUrl, ENT_QUOTES, 'UTF-8'); ?>">
  <title>د نوا اپلیکیشن ډاونلوډ</title>
  <style>
    :root {
      --bg: #ffffff;
      --card: #f7f9f9;
      --text: #0f1419;
      --muted: #536471;
      --border: #eff3f4;
      --accent: #0088ff;
      --accent-text: #ffffff;
    }
    @media (prefers-color-scheme: dark) {
      :root {
        --bg: #000000;
        --card: #16181c;
        --text: #e7e9ea;
        --muted: #71767b;
        --border: #2f3336;
        --accent: #1d9bf0;
        --accent-text: #ffffff;
      }
    }
    * { box-sizing: border-box; }
    body {
      margin: 0;
      min-height: 100vh;
      display: flex;
      align-items: center;
      justify-content: center;
      padding: 20px;
      background: var(--bg);
      color: var(--text);
      font-family: system-ui, -apple-system, "Segoe UI", Roboto, "Noto Naskh Arabic", Tahoma, sans-serif;
    }
    .card {
      width: 100%;
      max-width: 420px;
      background: var(--card);
      border: 1px solid var(--border);
      border-radius: 20px;
      padding: 28px 24px;
      text-align: center;
    }
    h1 {
      margin: 0 0 10px;
      font-size: 22px;
      font-weight: 700;
    }
    p {
      margin: 0 0 22px;
      font-size: 15px;
      line-height: 1.7;
      color: var(--muted);
    }
    .btn {
      display: inline-block;
      width: 100%;
      padding: 13px 20px;
      border-radius: 999px;
      background: var(--accent);
      color: var(--accent-text);
      text-decoration: none;
      font-size: 16px;
      font-weight: 700;
    }
    .alt {
      display: inline-block;
      margin-top: 14px;
      color: var(--accent);
      text-decoration: none;
      font-size: 14px;
    }
  </style>
</head>
<body>
  <div class="card">
    <h1>د نوا نوې نسخه (Nawa.apk)</h1>
    <p>که ډاونلوډ په اتومات ډول پیل نه شو، په لاندې تڼۍ کلیک وکړئ:</p>
    <a class="btn" href="<?php echo htmlspecialchars($apkUrl, ENT_QUOTES, 'UTF-8'); ?>">نوی اپلیکیشن ډاونلوډ کړئ</a>
    <a class="alt" href="<?php echo htmlspecialchars($releasesUrl, ENT_QUOTES, 'UTF-8'); ?>">د ریلیز پاڼه خلاصه کړئ</a>
  </div>
</body>
</html>
