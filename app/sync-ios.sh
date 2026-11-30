#!/bin/bash
# Makes or refreshes the iPhone project (ios/) from www/: run ./build-www.sh first (REAL_ADS=1 for a store build).
# Capacitor 8 uses Swift Package Manager, so this runs on Linux; Codemagic builds the app on a Mac and sends it to
# TestFlight (codemagic.yaml at the repo root). Commit ios/ afterwards, including ios/App/App/public.
set -euo pipefail
cd "$(dirname "$0")"
export PATH=/opt/node/bin:$PATH
NAME='Squadron Battle'; BUNDLE='uk.salsbury.squadronbattle'; BG='#070B1C'
IOS_ADMOB_APP_ID='ca-app-pub-9848402473053111~4445906145'   # AdMob > Apps > Squadron Battle iOS app ID (ca-app-pub-...~...). Empty = Google's test adverts
IOS_GOOGLE_CLIENT_ID='597563457291-bs0glo9laiib4iq8vmoba8c9i29kkij1.apps.googleusercontent.com'  # Google Cloud > Credentials > iOS client for $BUNDLE (same value as in build-www.sh). Empty = Sign in with Apple only
VERSION=1.1.2 # iOS-only: ahead of Android versionName 1.1.1 (ATT + no code box, 2026-11-30); next Android sync must not go lower
TRACKING='Squadron Battle shows a short advert when you choose one for an extra ship. Allowing tracking lets Google pick adverts that suit you; saying no still lets you play.'

# Sign in with Apple is switched on for the iPhone sync only, so the Android build is untouched.
cp capacitor.config.json .capacitor.config.android.json
trap 'mv .capacitor.config.android.json capacitor.config.json' EXIT
python3 -c "import json; c = json.load(open('capacitor.config.json')); c['plugins']['SocialLogin']['providers']['apple'] = True; json.dump(c, open('capacitor.config.json', 'w'), indent=2)"
[ -d ios ] || npx cap add ios
npx cap sync ios
mv .capacitor.config.android.json capacitor.config.json; trap - EXIT

python3 src/ios-setup.py "$NAME" "$BUNDLE" "$VERSION" "$IOS_ADMOB_APP_ID" "$IOS_GOOGLE_CLIENT_ID" "$TRACKING"
python3 src/make-ios-assets.py src/icons/square.svg "$BG" ios/App/App/Assets.xcassets
# Codemagic doesn't run build-www.sh (it needs the live site), so the built page and its config are committed.
sed -i '/^App\/App\/public$/d; /^App\/App\/capacitor.config.json$/d; /^App\/App\/config.xml$/d' ios/.gitignore
echo "iPhone project ready ($NAME $VERSION)"
