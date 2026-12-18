# Changelog

## 0.1.0

- The repository's start: rules (CLAUDE.md), the plan (README), IIAB's settings for a Faya Spot
  (`local_vars.example.yml`), the recipe (`install.sh`), and notes on the test image
  (`docs/test-image.md`).
- GitHub checks the shell scripts (ShellCheck) and the YAML files (yamllint), and runs `install.sh`
  twice in test mode on Ubuntu.
- Each step can be turned off in `/etc/faya-spot/settings.conf` (see `settings.example.conf`).
- First step, reaching the box by name (plans#36): the box's DNS answers `faya.spot`, and Firefox's
  canary name gets "no such name", so Firefox keeps using the box's DNS.
- Second step (plans#36): the box answers as `faya.spot` in the address bar instead of sending people to
  `box.lan`.
- IIAB's settings: the Wi-Fi is named "Faya Spot", and the captive portal page lists `faya.spot` and
  `box.lan` (instead of `box.local`).
