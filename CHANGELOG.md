# Changelog

## 0.1.0

- The repository's start: rules (CLAUDE.md), the plan (README), IIAB's settings for a Faya Spot
  (`local_vars.example.yml`), the recipe (`install.sh`), and notes on the test image
  (`docs/test-image.md`).
- GitHub checks the shell scripts (ShellCheck) and the YAML files (yamllint), and runs `install.sh`
  twice in test mode on Ubuntu.
- Each step can be turned off in `/etc/faya-spot/settings.conf` (see `settings.example.conf`).
- First step, reaching the box by name (#14): the box's DNS answers `faya.spot`, and Firefox's
  canary name gets "no such name", so Firefox keeps using the box's DNS.
- IIAB's settings: the box's own name is `faya.spot` (`iiab_hostname: faya`, `iiab_domain: spot`), the
  Wi-Fi is named "Faya Spot", and the captive portal page lists `faya.spot`, then `box.lan`.
- The DNS step also answers `box.lan`, and a second step sends `box.lan` addresses to `faya.spot`, so the
  address bar always shows `faya.spot` (#14).
- Surviving power cuts (plans#22): the system log stays in memory, and Kolibri, Calibre-Web, Kiwix, the
  hotspot, the captive portal, and a few other services restart by themselves if they crash. A shutdown
  button can be turned on, with its pin as a setting. Moodle, Sugarizer, and Munin
  are off on real boxes (IIAB's settings), since they write the most to the SD card; the test Pi keeps them on.
- The test image notes list the Wikipedia for Schools ZIM added to the test Pi since the image
  (`docs/test-image.md`): 10,234 articles with pictures, 1.31 GB, built on 2026-12-18.
- Kolibri's HTML5 apps, PDFs, and exercises load from computers on the wired network, not only on the hotspot:
  a fixed port for them (8010), let in by our own firewall rule.
- Setting the clock from visitors' devices after a power cut (plans#22), using the time IIAB's home page
  already sends, once several devices agree. Its numbers are settings.
- The Edugame Hub in Kolibri (edugame-hub#30): a pinned release of its plugin, its Server Games, and Wiki
  BLAZE pointed at the Wikipedia for Schools file.
- faya.local works from the wired network even when Windows looks up only its IPv6 addresses: IPv6 visitors
  to the web server and Kolibri (including its content port, for Firefox) are passed on to them.
- A second Calibre-Web for videos at `/videos` (talking-pages#20), with its own library, settings, users, and
  session cookie, run from IIAB's installed Calibre-Web. IIAB's settings now install our Calibre-Web fork
  (`calibreweb_repo_url`), which the second instance needs.
- A way back home from every app (#13): a "Faya Home" tab at the top centre of every app's pages,
  Kiwix's included, and a link in the menus of Moodle, Kolibri, and Nextcloud, each named by its own setting.
- The plan and the recipe's task issues now live in this repository (#18), and the notes link to them.
- Nextcloud's menu no longer shows Office, which can't open documents without a document server, and gains
  Talk (chat only: calls need HTTPS), Notes, Calendar, Contacts, Tables, and Forms, in a set order that starts
  with Faya Home and Files.
- Kolibri as the box's sign-in provider (plans#25): its OpenID Connect plugin, its signing key, and nginx
  fixes for its sign-in page and its discovery document (for testing on the Pi).
- The Faya Home tab is on Nextcloud's pages too, shows who is signed in (their first name, or its initial by
  app, with a menu for the whole name and signing out of the program and Kolibri together), and signs a program out when
  the person signed in to Kolibri changes, signs out, or times out unused. On the home page it shows only the
  name; on phones only the house and the initial; and its place on each app's pages is a setting
  (Nextcloud's: 10% from the right). It shows Kolibri's full name for accounts made with Kolibri, and when
  someone is signed in to Kolibri but not to the app, a link to sign in there with Kolibri.
  Its menu lists the box's apps (`FAYA_HOME_BUTTON_APPS`), marking those that sign in with Kolibri as
  signed in or not, with a link to sign in; with nobody signed in, an arrow opens it. On Calibre-Web's and
  Nextcloud's sign-in pages, "Sign in with Kolibri" comes first, and the name and password form folds
  away under "Sign in as an admin".
- "Sign in with Kolibri" in Calibre Books, Calibre Videos, and Nextcloud (for testing on the Pi).
- The two Calibre-Webs are titled "Calibre Books" and "Calibre Videos", each a setting.
