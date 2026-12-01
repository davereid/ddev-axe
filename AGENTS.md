# ddev-axe

DDEV add-on that adds a `ddev axe` command (`commands/web/axe`), running `@axe-core/cli` in the web container with Debian's Chromium (`config.axe.yaml`).

## Conventions

- Chromium and chromedriver come only from `webimage_extra_packages` in `config.axe.yaml`, so other add-ons that list the same packages share one install. Don't add a Dockerfile for the browser, and find binaries with `command -v` rather than fixed paths. The README's "Sharing Chromium with other add-ons" section documents this for other add-on authors; keep it in sync.
- The defaults (`--tags wcag2a,wcag2aa,wcag21a,wcag21aa`, `--exit`, sitemap priority filtering) match davereid/axe-sitemap-action. Change them in both places, or not at all.
- `AXE_CORE_CLI_VERSION` in `commands/web/axe` pins `@axe-core/cli`. Renovate updates it through the regex manager in `renovate.json`, so keep the `AXE_CORE_CLI_VERSION=<version>` line in that form.
- Write commit messages and pull request titles as [conventional commits](https://www.conventionalcommits.org/): `feat:`, `fix:`, `docs:`, `test:`, `ci:` or `chore:`.

## Tests

- `tests/test.bats` installs the add-on in a temporary DDEV project named `test-ddev-axe`, serving the pages and sitemaps in `tests/testdata/` (their URLs use that project name), and checks that `ddev axe` passes and fails as expected, including `--sitemap`, sitemap indexes and `--min-priority`.
- Run them on the host (they need DDEV), skipping the test of the published release: `bats ./tests/test.bats --filter-tags '!release'`.
- Run `shellcheck commands/web/axe` after changing the command.
