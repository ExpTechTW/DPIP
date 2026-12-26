#!/usr/bin/env bash
#
# Storage gate — two rules about where persisted data may be touched.
#
# 1. `SharedPreferences` is gone — package and all. Settings live in SQLite,
#    reached through the typed `SettingsStore` facade, whose methods take a
#    `SettingKey` and never a raw `String`, so an ad-hoc key cannot reach
#    storage. Nothing may import the package; it is not a dependency.
#
# 2. SQLite (`sqlite_async`, and the `sqlite3` / `sqflite` FFI beneath it) is
#    opened and schema'd only by the stores that own a table, plus bootstrap
#    (which mints the handles). A feature reaching for a SqliteDatabase would
#    be a feature able to drop somebody else's table — which is exactly what
#    "clearing the cache must not delete anything else" is about.
#
#    A new store adds its file to `sqlite_allow` in the same change.
#
# Sibling to tool/check/layering.sh / check_l10n.sh; zero new packages.
# See ARCHITECTURE.md → Persistence.
set -euo pipefail
cd "$(dirname "$0")/../.."

sqlite_allow='lib/bootstrap.dart
lib/core/settings/settings_store.dart
lib/core/logging/log_store.dart
lib/core/storage/app_database.dart
lib/core/storage/ml_model_store.dart
lib/core/storage/trem_station_store.dart
lib/core/astro/tle_store.dart
lib/core/meshtastic/data/mesh_store.dart
lib/core/meshtastic/data/mesh_store_schema.dart
lib/core/network/cache/etag_byte_budget.dart
lib/core/network/cache/etag_cache_schema.dart
lib/core/network/cache/etag_touch_buffer.dart
lib/core/network/cache/etag_cache_store.dart
lib/core/network/network_usage_store.dart
lib/core/geo/track/location_track.dart'

fail=0
while IFS= read -r file; do
  # Match import AND export (a re-export re-exposes the API just as well), any
  # quote style, and the whole shared_preferences* family — the platform
  # interface / platform impls drive the SAME native store, so no trailing '/'.
  if grep -qE "(import|export)[[:space:]]+['\"]package:shared_preferences" "$file"; then
    echo "  ✗ $file reaches shared_preferences — settings live in SQLite;"
    echo "    use SettingsStore (lib/core/settings/settings_store.dart)"
    fail=1
  fi
  # The sqlite3 FFI is likewise store-only: raw handles bypass the pool's lock
  # discipline that sqlite_async exists to provide.
  #
  # `sqlite_async` is named on its own because `package:sqlite3` is not a
  # prefix of `package:sqlite_async`: a pattern for the FFI alone let the pool
  # through, and the pool (SqliteDatabase) is the API a feature would actually
  # reach for.
  if grep -qE "(import|export)[[:space:]]+['\"]package:(sqflite|sqlite3|sqlite_async)" "$file"; then
    case "
$sqlite_allow
" in
      *"
$file
"*) ;;
      *)
        echo "  ✗ $file opens SQLite directly — go through the store that owns"
        echo "    the table (see lib/core/storage/app_database.dart), or add a new"
        echo "    store to sqlite_allow in tool/check/storage.sh"
        fail=1
        ;;
    esac
  fi
done < <(find lib -name '*.dart' ! -name '*.g.dart' ! -name '*.freezed.dart' | sort)

if [ "$fail" -ne 0 ]; then
  echo ""
  echo "Storage gate failed — route persistence through the store that owns it."
  exit 1
fi
echo "Storage gate OK — settings via SettingsStore; SQLite only in its stores."
