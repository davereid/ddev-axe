#!/usr/bin/env bats

# Bats is a testing framework for Bash
# Documentation https://bats-core.readthedocs.io/en/stable/
# Bats libraries documentation https://github.com/ztombol/bats-docs

# For local tests, install bats-core, bats-assert, bats-file, bats-support
# And run this in the add-on root directory:
#   bats ./tests/test.bats
# To exclude release tests:
#   bats ./tests/test.bats --filter-tags '!release'
# For debugging:
#   bats ./tests/test.bats --show-output-of-passing-tests --verbose-run --print-output-on-failure

setup() {
  set -eu -o pipefail

  # Override this variable for your add-on:
  export GITHUB_REPO=davereid/ddev-axe

  TEST_BREW_PREFIX="$(brew --prefix 2>/dev/null || true)"
  export BATS_LIB_PATH="${BATS_LIB_PATH}:${TEST_BREW_PREFIX}/lib:/usr/lib/bats"
  bats_load_library bats-assert
  bats_load_library bats-file
  bats_load_library bats-support

  export DIR="$(cd "$(dirname "${BATS_TEST_FILENAME}")/.." >/dev/null 2>&1 && pwd)"
  export PROJNAME="test-$(basename "${GITHUB_REPO}")"
  mkdir -p "${HOME}/tmp"
  export TESTDIR="$(mktemp -d "${HOME}/tmp/${PROJNAME}.XXXXXX")"
  export DDEV_NONINTERACTIVE=true
  export DDEV_NO_INSTRUMENTATION=true
  export CI=true
  ddev delete -Oy "${PROJNAME}" >/dev/null 2>&1 || true
  cd "${TESTDIR}"
  # Pages and sitemaps to check. The sitemaps' URLs use the project name test-ddev-axe.
  cp "${DIR}"/tests/testdata/* "${TESTDIR}"
  run ddev config --project-name="${PROJNAME}" --project-tld=ddev.site
  assert_success
  run ddev start -y
  assert_success
}

health_checks() {
  # The primary URL is checked by default, and index.html has no violations.
  run ddev axe
  assert_success
  assert_output --partial "Testing complete of 1 pages"
  assert_output --partial "0 violations found"

  # An image without alt text fails WCAG 2 A.
  run ddev axe "https://${PROJNAME}.ddev.site/missing-alt.html"
  assert_failure
  assert_output --partial 'Violation of "image-alt"'

  # Options are passed on to axe: without image-alt, the page passes.
  run ddev axe --disable image-alt "https://${PROJNAME}.ddev.site/missing-alt.html"
  assert_success

  # --sitemap checks every URL in /sitemap.xml.
  run ddev axe --sitemap
  assert_failure
  assert_output --partial "Checking 3 URLs from https://${PROJNAME}.ddev.site/sitemap.xml"
  assert_output --partial 'Violation of "image-alt"'
  refute_output --partial "no <priority>"

  # index.html has no priority, so it counts as 0.5: included at 0.5, left out at 0.8.
  run ddev axe --sitemap --min-priority=0.5
  assert_failure
  assert_output --partial "Checking 3 URLs from"
  assert_output --partial "Sitemap URLs with no <priority>, counted as 0.5: 1"

  run ddev axe --sitemap --min-priority=0.8
  assert_success
  assert_output --partial "Checking 1 URLs from"
  assert_output --partial "Sitemap URLs with no <priority>, counted as 0.5: 1"

  # A sitemap index is followed to its sitemaps.
  run ddev axe "--sitemap=https://${PROJNAME}.ddev.site/sitemap-index.xml"
  assert_failure
  assert_output --partial "Checking 3 URLs from"

  run ddev axe --min-priority=0.8
  assert_failure
  assert_output --partial "--min-priority only works with --sitemap"

  # Priorities range from 0.0 to 1.0.
  run ddev axe --sitemap --min-priority=1.5
  assert_failure
  assert_output --partial "--min-priority must be a number from 0.0 to 1.0"

  run ddev axe --sitemap --min-priority=abc
  assert_failure
  assert_output --partial "--min-priority must be a number from 0.0 to 1.0"
}

teardown() {
  set -eu -o pipefail
  ddev delete -Oy "${PROJNAME}" >/dev/null 2>&1
  # Persist TESTDIR if running inside GitHub Actions. Useful for uploading test result artifacts
  # See example at https://github.com/ddev/github-action-add-on-test#preserving-artifacts
  if [ -n "${GITHUB_ENV:-}" ]; then
    [ -e "${GITHUB_ENV:-}" ] && echo "TESTDIR=${HOME}/tmp/${PROJNAME}" >> "${GITHUB_ENV}"
  else
    [ "${TESTDIR}" != "" ] && rm -rf "${TESTDIR}"
  fi
}

@test "install from directory" {
  set -eu -o pipefail
  echo "# ddev add-on get ${DIR} with project ${PROJNAME} in $(pwd)" >&3
  run ddev add-on get "${DIR}"
  assert_success
  run ddev restart -y
  assert_success
  health_checks
}

# bats test_tags=release
@test "install from release" {
  set -eu -o pipefail
  echo "# ddev add-on get ${GITHUB_REPO} with project ${PROJNAME} in $(pwd)" >&3
  run ddev add-on get "${GITHUB_REPO}"
  assert_success
  run ddev restart -y
  assert_success
  health_checks
}
