# Changelog

## 0.1.0

- The repository's start: rules (CLAUDE.md), the plan (README), IIAB's settings for Faya boxes
  (`local_vars.example.yml`), the recipe (`install.sh`), and notes on the test image
  (`docs/test-image.md`).
- GitHub checks the shell scripts (ShellCheck) and the YAML files (yamllint), and runs `install.sh`
  twice in test mode on Ubuntu.
- Each step can be turned off in `/etc/faya-spot/settings.conf` (see `settings.example.conf`).
- First step, reaching the box by name (plans#36): the box's DNS answers `faya.spot`, and Firefox's
  canary name gets "no such name", so Firefox keeps using the box's DNS.
