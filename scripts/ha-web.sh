#!/bin/bash

# Wraps the official docker-entrypoint.sh for the web main container.
#
# ha-bootstrap.sh (init container) already runs clear-cache + migrate under a
# distributed lock before this container starts, and records completion per
# revision in data/.bootstrap-ready. The official entrypoint's own
# actionMigrate() (triggered by apache2-foreground) runs the same EspoCRM
# core `migrate` command again with no lock, colliding with clearCache()'s
# full data/cache wipe on the shared RWX PVC while other pods are serving
# traffic. This wrapper skips that redundant re-run once the
# instance is installed, while still keeping the permission fix that
# securityContext relies on (as a conditional chown instead of the official
# recursive setPermissions). On a genuinely fresh install, the official flow
# runs completely unmodified.

set -euo pipefail

# Clear positional parameters before sourcing: the official entrypoint ends
# with `exec "$@"`, and a stray argument here would turn that into `exec ""`
# and abort this wrapper under `set -e`. With none set, sourcing only defines
# its functions without tripping its own apache2*/php-fpm gate or exec.
set --
source /usr/local/bin/docker-entrypoint.sh

# The official setPermissions() runs `chown -R www-data:www-data` on data, custom and client/custom.
# Only root can do that. As www-data the files are already usable (fsGroup), so make it a no-op
# and let the install/migrate flow run unchanged.
if [ "$(id -u)" != "0" ]; then
  setPermissions() { :; }
fi

warnInsecureCredentials
warnLegacyInstallation

IS_INSTALLED="$(bin/command config:get isInstalled 2>/dev/null || echo false)"

if [ "$IS_INSTALLED" != "true" ]; then
  echo "info: Instance not installed yet — running the official entrypoint's install flow."
  start
elif isLegacy; then
  echo "info: Legacy installation layout detected — skipping unsupported startup steps, same as the official entrypoint."
else
  echo "info: Instance already installed — bootstrap init container already migrated this revision under lock; skipping redundant clear-cache/migrate."
  copyPublicFiles
  copyClientFiles
  # Only touch objects with wrong ownership: a recursive chown writes metadata
  # for every file, which is very slow on network volumes.
  # Only root can change ownership, so this is skipped when running as www-data.
  if [ "$(id -u)" = "0" ]; then
    find "${CUSTOM_RESOURCE_LIST[@]}" \( ! -user www-data -o ! -group www-data \) \
      -exec chown www-data:www-data {} +
  fi
fi

applyConfigEnv

exec apache2-foreground
