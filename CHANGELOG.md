# Changelog

## 0.1.2

- One Calibre-Web library for books, videos, and audio (#61). The second Calibre-Web, at `/videos`, is gone, and so are its
  settings (`FAYA_CALIBRE_WEB_VIDEOS...`). The home page's Books and Videos tiles open Calibre-Web's page for each, which
  needs a Calibre-Web from 28 December 2026 or later. Its title is "Calibre Library" (`FAYA_CALIBRE_WEB_TITLE`). A box
  that had the second one should start again from the clean image.
- A dark theme for Kolibri (`73-kolibri-dark-theme.sh`, #33): a Theme page in its side menu, with Auto, Light, and Dark,
  kept with each person's account, and tidier channel cards, which people can turn off there. It installs the theme's
  0.1.2.
- The Edugame Hub 0.3.1, up from 0.3.0.
- Updating the Edugame Hub also updates its games when they changed but kept their version. Before, a box kept the old
  ones (#27).
- The new test image is tested: restored to a card, then the recipe run on it twice (#27).
- When the Edugame Hub, Kolibri's dark theme, or our BentoPDF build has a new release, a workflow opens a pull request
  that updates the recipe to it (`tools/new-releases.py`, `docs/design.md`).
- A public page about the Android app at `faya.spot/app`, and its privacy policy, in English and French (`site/app/`,
  `docs/app-page.md`). The app can't be downloaded yet, and the page says so.
- Kolibri's dark theme 0.1.3, up from 0.1.2.
- An app store for Android phones (`83-app-store.sh`, plans#27), from our
  [offline app store](https://github.com/togetherings-org/offline-app-store): a "Phone apps" page at `/app-store/`, and a
  mirror of the F-Droid store with only those apps, so the F-Droid app can update them from the box. It takes
  about 600 MB. The page is in English and French, and takes the theme chosen in the box toolbar. It also has Kolibri's
  app, which isn't on F-Droid.
- The design notes say what the name Faya Spot covers, and how a box's address and Wi-Fi name will work (#67).
- An article's contents in Kiwix (`84-kiwix-contents.sh`, #63), for Wikipedia, Wiktionary, and other wikis: a list beside
  the article on wide screens, and sections that open and close on phones.
- On boxes with Calibre, Calibre-Web finds it by itself, so it can convert ebooks, and downloads don't wait for it
  (`76-calibre.sh`, calibre-web#30).
- The library is at `/library` on new boxes (`calibreweb_url1` in `local_vars.example.yml`, #61), with
  `/library/books`, `/library/videos`, `/library/audio`, and `/library/images`. Signing in with Kolibri, the home page's
  tiles and search, and the Passwords page use the address that the box has, so a box with it at `/books` still works.
- A website for Faya Spot at `faya.spot/site` (`website/`, `docs/website.md`, #77), in English and French, light and dark: what a Faya
  Spot is, a page for each of its projects, and the plans. The app's page and its privacy policy moved there, from `/app`
  to `/site/app`. Every address outside `/site` still shows how to connect to a box.
- The public help page links to the website: "About Faya Spot" at the top, and a second link on addresses that have a page there,
  such as "About Collections" on `/collections`. Its button now keeps what's after a `?` or a `#`, so it opens the same lesson
  or article on the box.
- The website has About, one Guide for setting up a box and looking after it, and Front Desk in the menu, with a color of its own. The menu
  ends with two drop-downs, our websites and the languages, in place of the row at the bottom. Visits are counted with GoatCounter.
- The home page and the box toolbar are in the same blue as Edugame, in the light and dark themes. In the dark theme, links
  and outlines are a lighter blue, so they're easy to see. Front Desk's page at `faya.spot/site/front-desk` is in it too.
- A list of the articles that our Wikipedia for Schools file doesn't have and should, by subject and priority
  (`docs/wikipedia-for-schools-missing.csv`, #82).

## 0.1.1

- A public help page for `faya.spot` (`site/`, `docs/help-page.md`, #14), in English and French: people who open it
  over the internet, usually with mobile data on, see how to get to their box. It never forces HTTPS, which browsers could
  remember and then not open the box; checks look for that.
- IIAB's settings for new boxes (`local_vars.example.yml`): no detailed map of Sierra Leone, which can be added at any
  time from the Maps page, and no Internet Archive, which crashes on start (#24).
- IIAB's settings: the hotspot takes up to 24 devices, not 19 (`rpi3bplus_rpi4_wifi_firmware: 24`). This firmware
  can't join another Wi-Fi network at the same time, so the box gets the internet by cable only (`wifi_up_down: False`).
- Learners need their password to sign in to Kolibri, and can change it themselves (`71-kolibri-passwords.sh`,
  plans#25). IIAB's setup lets them in with only a username. Set once on each box, then left to the school.
- Sign out in the box toolbar signs out of every app that signs in with Kolibri, not only the one you're in. It also
  fixes a way the next person could stay in the last one's account: signing out of Nextcloud cleared the toolbar's
  notes about who had signed in to the other apps (#13). When someone signs out of Kolibri another way, or someone
  else signs in, the next page they open signs out of all the apps, and reading a book no longer loses the notes.
- The Faya mascot is the box's icon: the home page's logo and its browser tab icon (`FAYA_HOME_PAGE_LOGO` still changes
  both).
- A new test image, made with these settings, with no content and no test accounts (`docs/test-image.md`).
- `tools/test-accounts.py` makes test accounts and adds sample books and videos on a test box, and takes them out
  again (#17). It isn't part of the recipe, and refuses to run on a box that isn't marked as a test box.
- PDF tools: BentoPDF at `/bentopdf/`, from our offline build (`82-bentopdf.sh`, plans#66), with a "PDF tools" tile
  beside Files in Collaborate. The box toolbar sits to the right on its pages, clear of its name on phones.
- The README starts with the Faya mascot, which is Faya Spot's icon on the website and the plans page.
- GitHub tells the plans page and the project board when an issue here changes, as the other repositories do.
- Three notes in `docs/`, moved from #18, which now only says where the project stands: how it's designed
  (`design.md`), how we test (`testing.md`), and where the content comes from (`content.md`).
- The website moved to **faya.games** (it was faya.togetherings.org, which still leads there), so links to it changed.
- A licence for the recipe: MIT. The README says what it covers.
- New pictures on the home page (#13). Apps known by their names have their own, current logos: Kolibri, Moodle, Sugarizer,
  Wikipedia, and Wiktionary. The rest have ours: Books, Videos, Files, Chat, Maps, USB stick, and Admin Console (which had
  the Windows logo). Games has the Edugame logo. Our icons fill their square, with no white border.
- The home page's USB stick tile shows only while a stick is plugged in, first in Collaborate. An admin can keep it there
  all the time (`FAYA_HOME_PAGE_USB_ALWAYS=yes`). `docs/usb-sticks.md` says how teachers use one.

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
- faya.local gives out only the box's IPv4 address. With several IPv6 addresses, some local and some public,
  Firefox on one computer loaded the home page without its apps. The box also stops answering LLMNR,
  Windows' older way of finding names, which gave out only the IPv6 ones.
- A second Calibre-Web for videos at `/videos` (talking-pages#20), with its own library, settings, users, and
  session cookie, run from IIAB's installed Calibre-Web. IIAB's settings now install our Calibre-Web fork
  (`calibreweb_repo_url`), which the second instance needs.
- The box toolbar (#13): a small toolbar at the top of every app's pages, Kiwix's and Nextcloud's included,
  with a "Faya Home" link, and a link home in the menus of Moodle, Kolibri, and Nextcloud. Its account menu shows who is signed in (their first name, or its initial by app and on
  phones; Kolibri's full name for accounts made with Kolibri), which apps that sign in with Kolibri they're
  signed in to, with a link to sign in to the others, and Sign out, which signs out of the app and Kolibri
  together. It signs an app out when the person signed in to Kolibri changes, signs out, or times out
  unused. On the home page it shows only the account menu, and its place on each app's pages is a setting
  (Nextcloud's: 10% from the right). On Calibre-Web's and Nextcloud's sign-in pages, "Sign in with Kolibri"
  comes first, and the name and password form folds away under "Sign in as an admin".
  The toolbar leaves Maps' map files alone (nginx now knows their type), so the map shows again.
- The plan and the recipe's task issues now live in this repository (#18), and the notes link to them.
- Nextcloud's menu no longer shows Office, which can't open documents without a document server, and gains
  Talk (chat only: calls need HTTPS), Notes, Calendar, Contacts, Tables, and Forms, in a set order that starts
  with Faya Home and Files.
- Kolibri as the box's sign-in provider (plans#25): its OpenID Connect plugin, its signing key, and nginx
  fixes for its sign-in page and its discovery document.
- "Sign in with Kolibri" in Calibre Books, Calibre Videos, and Nextcloud (plans#25), at every name the box
  answers to. Kolibri's commands run only when something changes, then Kolibri restarts, since a command
  beside the running Kolibri can wipe its cache.
- The two Calibre-Webs are titled "Calibre Books" and "Calibre Videos", each a setting.
- A new home page (#13), ours at `/home/` in place of IIAB's (which stays as it is on disk): the box's name
  and logo (each a setting), search across the box (the apps, Kolibri's lessons, Wikipedia and Kiwix's other
  sites, Calibre Books and Videos, Maps' places, and the person's own Nextcloud files), and the apps in groups
  that open and close (Learn, Library, Explore, Collaborate, and Administration), light and dark. It reads
  IIAB's menu, so the Admin Console's menu editor still sets it. The groups and plainer tile titles
  (Lessons (Kolibri), Books, Files...) are written into IIAB's menu once, then left to the admin;
  `install.sh --reset-home-groups` writes them again. New tiles for Videos, Games, Chat, AWStats, and Munin.
- The box toolbar now has two parts, Apps and Account, that look the same in the home page's header and
  floating over an app. Apps lists the home page and its groups; Account adds settings for this device
  (theme, languages of content, and tiles with or without descriptions). It draws itself apart from the
  apps' styles. The home page has one name in every menu, from the box's hostname ("Faya Home" on `faya.spot`)
  unless `FAYA_HOME_LINK_NAME` sets it.
- New Nextcloud accounts start empty (#16), without their own copy of Nextcloud's sample files (about 63 MB each).
- Nextcloud's background jobs run every 5 minutes on a timer (#16), not only while someone has a page open.
- Email between people on the box (plans#28), read in Nextcloud Mail: everyone with a Kolibri account has an
  address at the box's own domain, with nothing to set up. Mail never leaves the box. The size of a mailbox and
  of attachments, the number of people for one email, and the file types that can't be sent are settings. The
  home page has an Email tile.
- The apps' own admin passwords (#17): the first time, each app's admin gets a random password of four words in
  place of the one IIAB publishes, also in apps that are turned off. Later changes are left alone. A Passwords
  tab in the Admin Console lists them, can reset them, and has a password generator.
- AWStats has the Box toolbar too: it opens in its view without frames, since a page of frames has no place for it,
  and the toolbar's script brings back its sidebar on wide screens.
- The home page's Library gets Kiwix sites added to the box since, with plain titles for Wiktionary (Dictionary) and
  WikiMed (Medical encyclopedia).
- On apps' sign-in pages, "Learners and teachers: sign in with your Kolibri account" shows only once
  "Sign in as an admin" is open.
- The box's content (#18): Wikipedia for Schools, WikiMed, and an English-only Wiktionary in Kiwix, and
  Blockly Games, Sciensation, and PhET's Middle School topic in Kolibri, from a list each box can change
  (`files/content.list`). It adds only what's missing, from a USB drive first, then the internet, and never deletes
  content.
