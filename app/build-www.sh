#!/bin/bash
# Copies the live Squadron Battle page from salsbury.uk into www/ for the Android and iPhone apps and adapts it:
# API calls go to https://salsbury.uk (window.SUK_API; sent natively by CapacitorHttp, so no CORS), no service
# worker, web-app manifest or website invitation gate, and the app shim (window.SUK_APP: native Google sign-in, plus
# Sign in with Apple on iPhone) loads before lib/auth.js, plus window.SQApp: a rewarded advert for the one extra ship
# per game and the one-off Full game purchase (stages 3 to 6).
# REAL_ADS=1 ./build-www.sh uses the real AdMob ad units (fill in REAL_* below first); otherwise Google's test units.
set -euo pipefail
SITE=${SITE:-/var/www/salsbury.uk}
cd "$(dirname "$0")"
# iPhone: Google's iOS OAuth client for uk.salsbury.squadronbattle (Google Cloud > Credentials, project salsbury-uk).
# Empty until Pete creates it: then the iPhone app offers Sign in with Apple only. Same value in sync-ios.sh, and add
# it to google_app_client_ids in /var/lib/salsbury-uk/config.php.
IOS_GOOGLE_CLIENT_ID='597563457291-bs0glo9laiib4iq8vmoba8c9i29kkij1.apps.googleusercontent.com'
# Real AdMob rewarded units for the "Squadron Battle" AdMob apps (Android and iOS). Empty until Pete creates them.
REAL_REWARDED='ca-app-pub-9848402473053111/4501921470' # 'Squadron Android extra ship'
REAL_INTERSTITIAL='ca-app-pub-9848402473053111/6680207304' # 'Squadron Android between games'
IOS_REAL_INTERSTITIAL='ca-app-pub-9848402473053111/6417463364' # 'Squadron iPhone between games'
IOS_REAL_REWARDED='ca-app-pub-9848402473053111/4628759038' # 'Squadron iPhone extra ship'
IOS_PRODUCT_ID='squadron_full_game' # App Store Connect product IDs are unique per developer account and Gangster Graham already has full_game
PRODUCT_ID='full_game' # Play Console > Monetise > In-app products and App Store Connect: one-off product with this ID
IOS_TEST_RW='ca-app-pub-3940256099942544/1712485313'
if [ "${REAL_ADS:-}" = 1 ]; then
  IN=$REAL_INTERSTITIAL; IIN=$IOS_REAL_INTERSTITIAL
  if [ -n "$REAL_REWARDED" ]; then RW=$REAL_REWARDED; TESTING=false
  else echo 'build-www: no Android advert unit yet, so the Android build uses test adverts (do not release it)' >&2; RW='ca-app-pub-3940256099942544/5224354917'; TESTING=true; fi
  if [ -n "$IOS_REAL_REWARDED" ]; then IRW=$IOS_REAL_REWARDED; ITESTING=false
  else echo 'build-www: no iPhone advert unit yet, so the iPhone build uses test adverts' >&2; IRW=$IOS_TEST_RW; ITESTING=true; fi
else IN='ca-app-pub-3940256099942544/1033173712'; IIN='ca-app-pub-3940256099942544/4411468910'; RW='ca-app-pub-3940256099942544/5224354917'; TESTING=true; IRW=$IOS_TEST_RW; ITESTING=true; fi

rm -rf www && mkdir -p www/squadron-battle
cp "$SITE"/squadron-battle/{index.html,game.js,icon-192.png,icon-512.png} www/squadron-battle/
cp -r "$SITE"/squadron-battle/lib www/squadron-battle/ # the game's own copies of the shared files and its fonts
cp src/sq-app.js src/sq-app.css src/app-back.js www/squadron-battle/
/root/ipad-work/salsbury-intro/refresh.sh src/splash # newest characters from the live games (Pete: every build); stops the build if it fails
cp -r src/splash www/splash && rm -f www/splash/render-sprites.mjs www/splash/sprites.json # the Salsbury games intro

python3 - "$IOS_GOOGLE_CLIENT_ID" "$RW" "$TESTING" "$PRODUCT_ID" "$IRW" "$ITESTING" "$IN" "$IIN" "$IOS_PRODUCT_ID" <<'PY'
import sys
igid, rw, testing, product, irw, itesting, inter, iin, iproduct = sys.argv[1:]
def patch(path, subs):
    s = open(path).read()
    for old, new in subs:
        if old not in s: sys.exit(f'build-www: "{old}" not found in {path}; the page changed, update build-www.sh')
        s = s.replace(old, new)
    open(path, 'w').write(s)

patch('www/squadron-battle/index.html', [
    ('<link rel="manifest" href="/squadron-battle/manifest.webmanifest">\n', ''),
    ('<link rel="apple-touch-icon" href="/squadron-battle/apple-touch-icon.png">\n', ''),
    ('<script src="/assets/play-gate.js?v=1" defer></script>\n', ''), # website-only invitation gate (apps are open)
    ('<script src="/squadron-battle/lib/auth.js',
     '<link rel="stylesheet" href="/squadron-battle/sq-app.css">\n'
     f'<script>window.SQ_APP_CONFIG = {{ rewardedId: "{rw}", interstitialId: "{inter}", testing: {testing}, productId: "{product}", '
     f'ios: {{ productId: "{iproduct}", rewardedId: "{irw}", interstitialId: "{iin}", testing: {itesting}, googleClientId: "{igid}" }} }};</script>\n'
     '<script>window.SUK_API = "https://salsbury.uk/api/index.php";</script>\n'
     '<script src="/squadron-battle/sq-app.js"></script>\n<script src="/squadron-battle/app-back.js"></script>\n<script src="/squadron-battle/lib/auth.js'),
    # the Salsbury games intro (src/splash): covers the page from the first paint, once per app start
    ('</head>\n<body data-screen="menu">\n',
     '<link rel="preload" href="/splash/sora-700-latin.woff2" as="font" type="font/woff2" crossorigin>\n'
     '<link rel="stylesheet" href="/splash/splash.css">\n</head>\n<body data-screen="menu">\n<div id="sgSplash" aria-hidden="true"></div>\n'
     "<script>window.SG_SPLASH = { dir: '/splash/', title: ['Squadron', 'Battle'], colors: ['#39d5ff', '#ff8a3d'], shadows: ['#0d5f7a', '#8a3a0c'] };</script>\n"
     '<script src="/splash/splash.js"></script>\n'),
    ('<script src="game.js', '<script src="/squadron-battle/game.js'), # the page moves to the root (below)
])
patch('www/squadron-battle/game.js', [
    ("sw: '/squadron-battle/sw.js', ", ''),
    ('<div class="row"><button class="btn" id="fullRestore" type="button">Restore purchase</button></div>' + '\n',
     '<div class="row"><button class="btn" id="fullRestore" type="button">Restore purchase</button></div>' + '\n'
     '  <div class="row" id="fullCodeRow"><button class="btn" id="fullCodeBtn" type="button">Have a code?</button></div>\n'
     '  <div class="row" id="fullCodeBox" hidden><input id="fullCode" type="text" autocomplete="off" autocapitalize="characters" spellcheck="false" placeholder="Enter code" aria-label="Code" style="flex:1;min-width:0;padding:.6em;font:inherit;text-transform:uppercase"><button class="btn primary" id="fullCodeGo" type="button">Unlock</button></div>\n'),
    ("    $('fullBtn').hidden = own; $('fullBuy').hidden = own;", "    $('fullBtn').hidden = own; $('fullBuy').hidden = own; $('fullCodeRow').hidden = own || !$('fullCodeBox').hidden; if (own) $('fullCodeBox').hidden = true;"),
    ("  APP.onChange(() => { if (!menu.hidden) renderMenu(); else syncFull(); });\n}",
     "  $('fullCodeBtn').onclick = () => { $('fullCodeBox').hidden = false; $('fullCodeRow').hidden = true; $('fullCode').focus(); };\n"
     "  $('fullCodeGo').onclick = async () => { const ok = await APP.redeem($('fullCode').value); $('fullMsg').textContent = ok ? 'Code accepted. Stages 3 to 6 are open.' : 'Code not recognised.'; if (ok) $('fullCode').value = ''; syncFull(); };\n"
     "  APP.onChange(() => { if (!menu.hidden) renderMenu(); else syncFull(); });\n}"),
])
PY
# The game is the app's start page. Capacitor serves www/index.html for every path without a file extension.
mv www/squadron-battle/index.html www/index.html
echo "www built ($([ "$TESTING" = true ] && echo test || echo REAL) ads)"
