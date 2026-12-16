#!/bin/bash
set -euo pipefail

echo "🧹 Resetting CrossOver bottles..."
pkill CrossOver 2>/dev/null && echo "✅ CrossOver processes killed." || true

echo "🕒 Modifying trial timestamps..."
DATETIME=$(/bin/date -u -v-3H '+%Y-%m-%d %H:%M:%S +0000')
echo "✅ New trial date set to: ${DATETIME}"

/usr/bin/defaults write com.codeweavers.CrossOver FirstRunDate -date "${DATETIME}"
/usr/bin/defaults write com.codeweavers.CrossOver SULastCheckTime -date "${DATETIME}"
echo "✅ Updated trial timestamps in preferences."

echo "🧹 Resetting CrossOver bottles..."
find "$HOME/Library/Application Support/CrossOver/Bottles/" -type f \
  \( -name ".eval" -o -name ".update-timestamp" \) -exec rm -f "{}" +

find "$HOME/Library/Application Support/CrossOver/Bottles/" -type f -name "system.reg" \
  -exec /usr/bin/sed -i '' '/cxoffice/{N;N;N;N;d;}' "{}" \;

echo "🎉 Script completed successfully! CrossOver trial extended."

# OLD SCRIPT
# echo "🧹 Resetting CrossOver bottles..."
# pkill CrossOver && echo "✅ CrossOver processes killed."
# echo "🕒 Modifying trial timestamps..."
# DATETIME=$(date -u -v -3H '+%Y-%m-%dT%TZ')
# echo "✅ New trial date set to: ${DATETIME}"
# defaults write com.codeweavers.CrossOver FirstRunDate -date "${DATETIME}"
# defaults write com.codeweavers.CrossOver SULastCheckTime -date "${DATETIME}"
# echo "✅ Updated trial timestamps in preferences."
# echo "🧹 Resetting CrossOver bottles..."
# find ~/Library/Application\ Support/CrossOver/Bottles/ -type f \( -name ".eval" -o -name ".update-timestamp" \) -exec rm -f "{}" +
# find ~/Library/Application\ Support/CrossOver/Bottles/ -type f \( -name "system.reg" \) -exec sed -i '' '/cxoffice/{N;N;N;N;d;}' "{}" \;
# echo "🎉 Script completed successfully! CrossOver trial extended."
