# Notes for working on this repository

- faya-spot holds everything we add to a stock Internet-in-a-Box (IIAB) to make a Faya Spot, as one recipe
  (`install.sh`) that sets up a box and repairs it after IIAB updates. How it's designed, how
  we test, and where the content comes from are in `docs/`.
- **Issue #18 ("Faya Spot: current progress", label `status`) has only the version, what's next, and what's done,** in
  under 2,000 characters. Anything still to do gets its own issue, and reference goes in `docs/`
  (togetherings-org/plans' README, "Current progress").
- **New issues** get the labels in togetherings-org/plans' README: `planned` or `idea`, `from-owner` or `from-claude`,
  and a kind when one fits (`bug`, `accessibility`, `translation`, `documentation`, `help wanted`).
- **Never edit IIAB's own files:** nothing under `/opt/iiab`, none of IIAB's nginx, systemd, or dnsmasq
  files, and none of the files its roles write. Add files of our own beside them instead (our own nginx
  section, our own unit, our own folders such as `/usr/local/share/faya-spot/`). The one exception is
  `/etc/iiab/local_vars.yml`, which IIAB expects operators to edit. One narrow exception more: the home
  page step writes its starting groups into IIAB's home page menu (`menu.json`) and tile files once, and
  changes them only while nobody else has since (it keeps a fingerprint), since the Admin Console is how
  admins change them after. Changing IIAB itself is the owner's decision.
- **Safe to run again:** `install.sh` and every step can run any number of times, on a new box or after an
  IIAB update. Each step checks before it changes anything and only changes what's missing or out of date.
  Running it twice in a row changes nothing the second time; test that.
- **No passwords in the repository:** not in scripts, examples, docs, tests, or commit messages. Examples
  leave them out or use IIAB's published placeholders. Steps that need a password read it from the box or ask
  for it; accounts a step creates get random passwords that the step records on the box, not here.
- **Never force HTTPS on `faya.spot`** (`docs/help-page.md`): no "Enforce HTTPS" in Settings > Pages, no
  `Strict-Transport-Security` header, no HSTS preload list, and only `http://` links to the box. Browsers can remember HTTPS, and
  then can't open the box, which only has HTTP. The public pages in `site/` and `website/` aren't part of the recipe.
- **On the internet, the root of `faya.spot` belongs to the box, and `/site` to the website** (`docs/website.md`): the website's pages all go
  under `/site`, and every other address shows the connection page, without forwarding. `website/pages/en` and `fr` keep the same parts
  and links: change both together. English there has American spelling.
- **The app's privacy policy** (`site/site/app/privacy/`) speaks for the owner: change it only with the owner's approval, and only to match
  what the app does (`docs/app-page.md`).
- One small step per change, each with its own switch, run by `install.sh`. Keep what IIAB's own settings
  can do in `local_vars.yml`, not in a step.
- Test every step on the test Pi (`ssh faya.local` on the home network, user `pi`), starting from the known good image in
  `docs/test-image.md`: restore it, run `install.sh` twice, then check in a browser from a computer and from
  a phone on the box's Wi-Fi. Change the Pi only through the recipe, except when only exploring.
- The Pi is for testing only. Ask the owner before anything that deletes data, reformats, or can't be undone.
- When something works or fails, note it in the issue it belongs to by editing the issue's description,
  not by commenting. Recipe tasks have issues here; broader plans that reach beyond the
  recipe (power cuts, Kolibri sign-in, messaging) stay in togetherings-org/plans.
- Shell scripts: `#!/usr/bin/env bash` with `set -euo pipefail`, run as root on Raspberry Pi OS (Debian 13),
  and kept to what a stock IIAB box has. `.gitattributes` keeps them with Unix line endings.
- Words people see (pages, menus, docs): plain words, sentence case, active voice, and the Oxford comma in
  English lists. Never add a language without asking the owner.
- Each step is a file in `steps/` (run in name order, sourced by `install.sh`) with its own switch in
  `settings.example.conf` (`FAYA_<NAME>=no` turns it off, and turning it off takes its changes out). Use the
  helpers in `lib.sh` (`put_file`, `remove_file`, `restart_service`) so test mode (`FAYA_ROOT`) works, and add
  a check for the step to the test-mode job in `.github/workflows/check.yml`.
- Every change: add to the CHANGELOG. **The version (`VERSION`) changes only in the first pull request after a
  release is published** (check the latest release first), never again before the next release: a significant
  update bumps the minor number (0.1.0 to 0.2.0), a smaller one only the patch (0.1.0 to 0.1.1). Later pull
  requests add to that version's CHANGELOG section (a plain `## X.Y.Z` heading).
- Changes reach `main` through pull requests only; the owner merges and publishes releases (tag `vX.Y.Z`).
  Never push to `main`.
