#!/usr/bin/env bash
set -euo pipefail

# ---------------------------------------------------------------------------
# Shared utilities for asdf-bmad-method plugin scripts
# ---------------------------------------------------------------------------

NPM_REGISTRY="https://registry.npmjs.org"
PACKAGE_NAME="bmad-method"

# Print an error message to stderr and exit with code 1
fail() {
  echo "asdf-bmad-method: ERROR: $*" >&2
  exit 1
}

# Print an info message to stderr
info() {
  echo "asdf-bmad-method: $*" >&2
}

# Ensure curl is present
check_curl() {
  command -v curl >/dev/null 2>&1 || fail "curl is required but not installed"
}

# Ensure node is present and >= 20
check_node_version() {
  if ! command -v node >/dev/null 2>&1; then
    fail "Node.js is required but not installed. Please install Node.js >= 20 first."
  fi
  local node_major
  node_major="$(node --version | sed 's/v//' | cut -d. -f1)"
  if [ "$node_major" -lt 20 ]; then
    fail "Node.js >= 20 is required (found v${node_major}.x). Please upgrade Node.js."
  fi
}

# Ensure npm is present
check_npm() {
  command -v npm >/dev/null 2>&1 || fail "npm is required but not installed"
}

# Fetch a URL, exit 1 on failure
fetch_url() {
  local url="$1"
  check_curl
  curl -fsSL "$url" || fail "Failed to fetch: $url"
}

# ---------------------------------------------------------------------------
# Version helpers (use node for reliable JSON parsing)
# ---------------------------------------------------------------------------

# Emit all stable (no prerelease) versions from the npm registry,
# sorted oldest-first, space-separated on one line.
list_stable_versions() {
  fetch_url "${NPM_REGISTRY}/${PACKAGE_NAME}" | node -e "
    'use strict';
    let d = '';
    process.stdin.on('data', c => d += c);
    process.stdin.on('end', () => {
      const pkg = JSON.parse(d);
      const stable = Object.keys(pkg.versions)
        .filter(v => !v.includes('-'))
        .sort((a, b) => {
          const av = a.split('.').map(Number);
          const bv = b.split('.').map(Number);
          for (let i = 0; i < 3; i++) {
            if (av[i] !== bv[i]) return av[i] - bv[i];
          }
          return 0;
        });
      process.stdout.write(stable.join(' '));
    });
  "
}

# Return the latest stable version (from the 'latest' npm dist-tag).
latest_stable_version() {
  fetch_url "${NPM_REGISTRY}/-/package/${PACKAGE_NAME}/dist-tags" | node -e "
    'use strict';
    let d = '';
    process.stdin.on('data', c => d += c);
    process.stdin.on('end', () => {
      const tags = JSON.parse(d);
      if (!tags.latest) { process.stderr.write('dist-tag latest not found\n'); process.exit(1); }
      process.stdout.write(tags.latest);
    });
  "
}

# Resolve any dist-tag (e.g. 'next') to its concrete version string.
resolve_dist_tag() {
  local tag="$1"
  fetch_url "${NPM_REGISTRY}/-/package/${PACKAGE_NAME}/dist-tags" | node -e "
    'use strict';
    const tag = process.argv[1];
    let d = '';
    process.stdin.on('data', c => d += c);
    process.stdin.on('end', () => {
      const tags = JSON.parse(d);
      if (!tags[tag]) {
        process.stderr.write('dist-tag \"' + tag + '\" not found\n');
        process.exit(1);
      }
      process.stdout.write(tags[tag]);
    });
  " "$tag"
}
