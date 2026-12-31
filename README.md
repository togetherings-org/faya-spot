# <img src="https://faya.games/brand/faya-mascot-rounded.svg" alt="" width="32" height="32"> Faya Spot

Everything Togetherings adds to a stock [Internet-in-a-Box](https://internet-in-a-box.org/) (IIAB) to make a
Faya Spot, as one recipe that sets up a box and repairs it after IIAB updates. It adds to IIAB and never edits
IIAB's own files. The name comes from the box's address, `faya.spot`, and is a play on "hotspot".

What's done and what's next is in [#18](https://github.com/togetherings-org/faya-spot/issues/18), and everything still to do
is in the [issues](https://github.com/togetherings-org/faya-spot/issues), also on the
[plans page](https://faya.games/plans/#faya-spot). More in [`docs/`](docs/): how it's
[designed](docs/design.md), how we [test](docs/testing.md), and where the [content](docs/content.md) comes from.

## How it fits together

1. **IIAB, installed its own way,** with our settings in [`local_vars.example.yml`](local_vars.example.yml):
   which apps to install, the Wi-Fi name ("Faya Spot"), the captive portal's addresses, and the admin user.
   Copy it to `/etc/iiab/local_vars.yml` before running IIAB's installer.
2. **This recipe,** [`install.sh`](install.sh), run as root on the box afterwards. It runs each of our steps.
   It's safe to run again at any time, and should be run again after every IIAB update to repair anything the
   update undid.

## Steps

Each change is its own small step, so a box can take the ones it wants. Each step has its own switch,
checks before it changes anything, and keeps its files outside IIAB's. GitHub checks the scripts and runs the
recipe in test mode on every pull request.

Each step is a file in [`steps/`](steps/), run in name order. To leave one out, copy
[`settings.example.conf`](settings.example.conf) to `/etc/faya-spot/settings.conf` on the box and turn it off
there; running `install.sh` again then takes that step's changes out.

Done:

- `10-dns.sh`, reaching the box by name ([#14](https://github.com/togetherings-org/faya-spot/issues/14)): the
  box's DNS answers `faya.spot` and `box.lan` with the box's address, and Firefox's canary name
  `use-application-dns.net` gets "no such name", so Firefox keeps using the box's DNS.
- `20-web-name.sh`, the address bar always shows `faya.spot` (#14): any `box.lan` address goes to the same
  page on `faya.spot`. It only works when IIAB's own name for the box is `faya.spot` (see below), and skips
  itself otherwise.
- `30-log-in-memory.sh`, writing less to the SD card
  ([plans#22](https://github.com/togetherings-org/plans/issues/22)): the system log stays in memory, capped at
  50 MB, so it starts empty after every restart.
- `40-restart-on-failure.sh` (plans#22): Kolibri, Calibre-Web, Kiwix, the hotspot, the captive portal, and a
  few other services start again by themselves if they crash.
- `45-kolibri-content-port.sh`: Kolibri's HTML5 apps, PDFs, and exercises load on computers on the wired
  network too, not only on the hotspot. Kolibri serves them from a second port, a random one unless set,
  which IIAB's firewall blocks from the wired side. The step fixes it at Kolibri's main port plus one (8010)
  and lets that one port in, putting the rule back whenever IIAB rebuilds its firewall.
- `46-ipv6-relay.sh`: faya.local works from computers on the wired network even when Windows looks up only
  its IPv6 addresses. IIAB's web server (80) and Kolibri (8009, and its content port while
  `45-kolibri-content-port.sh` is on) only listen on IPv4, so a small relay of systemd's takes IPv6
  visitors on those ports and passes them on. Firefox needs it for Kolibri's content frame even when it
  has the IPv4 address. On the wired network, faya.local is the
  name to use, with the box's IP address as the fallback; faya.lan only works with some routers.
- `47-local-name-ipv4.sh`: faya.local gives out only the box's IPv4 address, so a browser doesn't load a page
  from one kind of address and what's on it from another. avahi, which announces the name, runs with our
  copy of its settings (`/etc/faya-spot/avahi-daemon.conf`); Debian's file stays as it is. LLMNR, Windows'
  older way of finding names, is turned off on the box, since it answered with only IPv6 addresses.
- `50-shutdown-button.sh` (plans#22), off unless turned on: a button between a pin and ground shuts the Pi
  down cleanly, using Raspberry Pi OS's own `gpio-shutdown`. The pin is a setting
  (`FAYA_SHUTDOWN_BUTTON_PIN`, 17 if unset); `settings.example.conf` says which pins suit which boxes.
- `60-time-from-devices.sh` (plans#22): after a power cut, a box with no clock board starts from the time it
  last saved. IIAB's home page already sends each visitor's time to IIAB, which would set the clock from a
  single device; our nginx file passes it to a small helper of ours instead, which sets the clock once
  enough devices agree, keeps checking for a while, and can correct itself, but never to before the
  time the box started from. It does nothing once the time has come from the internet. How it decides is at
  the top of [`files/time-from-devices.py`](files/time-from-devices.py); its numbers are settings.
  IIAB's menu setting `allow_server_time_update` (in the Admin Console's menu settings) turns the sending on
  and off.
- `65-content.sh` ([docs/content.md](docs/content.md)): the box's content, from the
  list in [`files/content.list`](files/content.list): Wikipedia for Schools, WikiMed, and Wiktionary in
  Kiwix, and Blockly Games, Sciensation, and PhET's Middle School topic in Kolibri. It adds only what's missing,
  from a USB drive if there is one, and downloads the rest. It never deletes content. See
  [Content](#content).
- `70-edugame-hub.sh` (edugame-hub#30): the Edugame Hub's Kolibri plugin, from a pinned release's offline
  bundle (`FAYA_EDUGAME_HUB_VERSION`, checked against the release's checksums), with the release's Server
  Games (Wiki BLAZE and Smoke Signals). Wiki BLAZE uses the Wikipedia for Schools file Kiwix already
  serves, unless an administrator chose another on the hub's Setup page. Skipped on boxes without Kolibri.
- `73-kolibri-dark-theme.sh` (#33): a dark theme for Kolibri, from a pinned release of our plugin,
  [kolibri-dark-theme](https://github.com/togetherings-org/kolibri-dark-theme) (`FAYA_KOLIBRI_DARK_THEME_VERSION`,
  checked against the release's checksums). People choose Auto, Light, or Dark on the Theme page in Kolibri's side
  menu, and Kolibri keeps it with their account. Skipped on boxes without Kolibri.
- `75-calibre-web-books.sh` (#13): IIAB's Calibre-Web is titled "Calibre Books" (the logo text at the
  top of its pages) instead of "Internet in a Box", as a setting (`FAYA_CALIBRE_WEB_BOOKS_TITLE`). Turning it
  off puts back the title it had.
- `76-calibre.sh` ([calibre-web#30](https://github.com/togetherings-org/calibre-web/issues/30)): on boxes with
  Calibre, tells Calibre-Web where it is, so it can convert ebooks. It also turns off adding each book's
  details to the file on every download, which is slow when a class gets the same book. An admin's own choices
  are left alone, and it works with IIAB's Calibre-Web too. Skipped where Calibre isn't installed.
- `80-calibre-web-videos.sh` ([talking-pages#20](https://github.com/togetherings-org/talking-pages/issues/20)):
  a second Calibre-Web at `/videos`, so videos get their own library instead of mixing with the books at
  `/books`. It runs IIAB's installed Calibre-Web a second time, with its own library
  (`/library/calibre-web-videos`), settings, users, port (8084), and session cookie, so people can be signed
  in to both at once. Its admin is "Admin", with a random password kept on the box in
  `/etc/faya-spot/calibre-web-videos-admin`. It needs our [Calibre-Web fork](https://github.com/togetherings-org/calibre-web),
  which `local_vars.example.yml` has IIAB install (`calibreweb_repo_url`); the fork can also sign people in
  with Kolibri or another OpenID Connect provider. Turning the step off keeps the library. Its title is
  "Calibre Videos" (`FAYA_CALIBRE_WEB_VIDEOS_TITLE`).
- `82-bentopdf.sh` ([plans#66](https://github.com/togetherings-org/plans/issues/66)): PDF tools at `/bentopdf/`
  (combine, split, fill in, sign, convert, and more), from a pinned release of our offline
  [BentoPDF build](https://github.com/togetherings-org/bentopdf-offline) (`FAYA_BENTOPDF_VERSION`, checked against
  the release's checksums). They work in each visitor's own browser, so PDFs never leave the device. It takes about
  400 MB. A build that isn't released yet can be tried from a file on the box (`FAYA_BENTOPDF_FROM`).
- `83-app-store.sh` ([plans#27](https://github.com/togetherings-org/plans/issues/27)): an app store for Android phones,
  with a "Phone apps" page at `/app-store/`, so phones install apps from the box, and a mirror of the F-Droid store with
  only those apps, so the F-Droid app can update them from the box too. From a pinned release of our
  [offline app store](https://github.com/togetherings-org/offline-app-store) (`FAYA_APP_STORE_VERSION`), checked against
  its checksums. A build that isn't released yet can be tried from a file on the box (`FAYA_APP_STORE_FROM`).
- `71-kolibri-passwords.sh` ([plans#25](https://github.com/togetherings-org/plans/issues/25)): learners need
  their password to sign in to Kolibri. IIAB's setup lets them in with only a username, even when they have a
  password, and that would open their files and email too. They can also change their own password. The step sets
  both once on each box; after that they're the school's, in Kolibri under Facility > Settings. A learner whose
  account has no password is asked to make one.
- `72-kolibri-sign-in.sh` ([plans#25](https://github.com/togetherings-org/plans/issues/25)): Kolibri becomes
  the box's sign-in provider (OpenID Connect), so people sign in to other apps with their Kolibri account.
  It installs Learning Equality's provider plugin and the library it needs, at pinned versions, makes
  Kolibri's signing key once, and adds nginx sections for Kolibri's discovery address.
- `84-kiwix-contents.sh` ([#63](https://github.com/togetherings-org/faya-spot/issues/63)): an article's contents in Kiwix,
  for Wikipedia, Wiktionary, and other wikis. Wide screens get a list beside the article, which marks the section being
  read. On phones, the main sections of longer articles start folded, and a tap opens one. nginx adds it to Kiwix's
  reader page, so the content files stay as they are, and it's looked for only in pages made by MediaWiki.
- `85-box-toolbar.sh` ([#13](https://github.com/togetherings-org/faya-spot/issues/13)): the box toolbar, a
  small toolbar at the top of every app's pages (not inside frames, so not in each Kolibri lesson), added by
  nginx through our small script, and in the home page's header.
  - Apps: the home page, named by the box's hostname ("Faya Home" on `faya.spot`, "Box Home" on `box.lan`) or
    by `FAYA_HOME_LINK_NAME`, then the home page's groups,
    each opening in place. Apps with a menu also get a link home in it
    with that name: Moodle's top menu (its own setting), Kolibri's side menu (a tiny plugin of ours,
    `files/faya_spot_home`), and Nextcloud's menu, through its official External sites app.
  - The account menu: who is signed in, by first name or initial (`FAYA_BOX_TOOLBAR_NAMES`), which apps
    that sign in with Kolibri they're signed in to, and Sign out, which signs out of Kolibri
    and all of those apps together. When someone signs out of Kolibri another way, or someone else signs in,
    the next page they open signs out of all of them too. Settings for this device: the theme (like the
    device, light, or dark) of the toolbar, the home page, and the app store, the languages of content, and
    tiles with or without descriptions.
  - On Calibre-Web's and Nextcloud's sign-in pages, "Sign in with Kolibri" comes first, and the name and
    password form folds away for admins.
  - AWStats opens in its view without frames, since a page of frames has no place for the toolbar, and our script
    puts its menu back in a sidebar.
  - Kiwix and Nextcloud compress their own pages, so our nginx file asks them for their pages uncompressed,
    built from IIAB's own sections. Where it sits on each app's pages is `FAYA_BOX_TOOLBAR_POSITIONS`.
- `89-home-page.sh` ([#13](https://github.com/togetherings-org/faya-spot/issues/13)): our home page at
  `/home/`, in place of IIAB's (IIAB's file stays as it is), runs last so other steps' apps have tiles.
  - The box's name and logo (`FAYA_HOME_PAGE_NAME`, `FAYA_HOME_PAGE_LOGO`), search across the box, the box
    toolbar in the header, and the apps in groups that open and close, light and dark. It reads IIAB's menu
    (`/library/www/html/home/menu.json`), so the Admin Console's menu editor still decides what it shows.
  - The starting groups (`files/home-groups.json`): Learn, Library, Explore (where IIAB puts new apps),
    Collaborate, and Administration, as IIAB's own "tabs" in its menu, with plainer tile titles and tiles
    for Videos, Games, PDF tools, Chat, Email, AWStats, and Munin. They're written once; once the menu or a tile is changed
    since, the step leaves it alone. `sudo ./install.sh --reset-home-groups` writes them again, keeping a copy
    of the menu in `/var/lib/faya-spot/home-page/`. IIAB adds an app it doesn't see in its first group to
    that group again, even when it's in another; the step takes those copies out.
  - Whose each tile's picture is, and where it comes from: [`files/home-icons/README.md`](files/home-icons/README.md).
  - The USB stick tile shows only while a stick is plugged in ([`docs/usb-sticks.md`](docs/usb-sticks.md)), or always with
    `FAYA_HOME_PAGE_USB_ALWAYS=yes`.
  - Kiwix sites added to the box since go to Library on the next run, while the menu is still the recipe's.
  - Turned off, IIAB's page, menu, and tiles come back as they were, where nobody changed them since.
- `86-nextcloud-starter-files.sh` (#16): new Nextcloud accounts start empty, instead of each getting its own
  copy of Nextcloud's sample files (about 63 MB each). Accounts that already have them keep them.
- `86-nextcloud-jobs.sh` (#16): runs Nextcloud's background jobs every 5 minutes, on a timer of ours. IIAB
  leaves them to run only while someone has a Nextcloud page open.
- `87-nextcloud-apps.sh` (#13): Nextcloud's apps, with Nextcloud's own commands.
  - Turns off apps that can't work on the box (`FAYA_NEXTCLOUD_HIDE_APPS`): Office, which is only an
    overview page without a document server (Collabora Online or ONLYOFFICE) that IIAB doesn't install.
  - Adds light apps that work offline (`FAYA_NEXTCLOUD_ADD_APPS`): Text, Talk, Notes, Calendar,
    Contacts, Tables, and Forms, from Nextcloud's app store, so the internet is needed the first time.
  - Turns off calls in Talk (`FAYA_NEXTCLOUD_TALK_CALLS`): its chat works over the box's plain HTTP, but
    browsers only allow the camera and microphone on HTTPS pages, so calls would fail.
  - Orders the menu (`FAYA_NEXTCLOUD_APP_ORDER`): Faya Home, Files, Mail, Talk, Photos, Notes, Calendar,
    Contacts, Tables, Forms, Activity, and Dashboard. Nextcloud keeps a menu order for each account only, so a
    timer of ours (`files/nextcloud-app-order.php`, every 15 minutes) gives it to new accounts too.
    Accounts that arranged their own menu keep it, and people still land on Files after signing in.
- `88-email.sh` ([plans#28](https://github.com/togetherings-org/plans/issues/28)): email between people on the
  box, read in Nextcloud Mail with nothing to set up. Postfix and Dovecot, from Debian, only reachable from the
  box itself (the internet is needed the first time).
  - Everyone with a Kolibri account has the address `<username>@<the box's domain>`, from IIAB's settings,
    within about a minute (`files/email-accounts.py`). After a change of the box's name, mail to the old
    address still arrives.
  - Mail never leaves the box, even with an internet connection. Other domains are refused.
  - Limits, each a setting: 100 MB for a mailbox, 10 MB for an email's attachments, 50 people for one email, and
    file types that can't be sent, by the end of their names (such as `.exe`; a renamed or zipped file
    gets through).
  - A deleted account's mailbox is set aside for 30 days, then removed. A new account with the same username
    starts with an empty one.
  - Admins of the box can read people's mail, as with any file on it.
- `88-sign-in-with-kolibri.sh` ([plans#25](https://github.com/togetherings-org/plans/issues/25)): Calibre
  Books, Calibre Videos, and Nextcloud get "Sign in with Kolibri" (`FAYA_SIGN_IN_WITH_KOLIBRI_APPS`). It adds
  each as a client in Kolibri, with a random secret it keeps in `/etc/faya-spot/kolibri-clients/` (readable
  by root only), at every name the box answers to (`FAYA_SIGN_IN_WITH_KOLIBRI_HOSTS`).
  - Calibre-Web: our fork's own sign-in settings. Nextcloud: its official OpenID Connect app (user_oidc),
    which makes an account the first time someone signs in, named by their Kolibri username, with their
    Kolibri full name as its display name.
  - Kolibri runs its commands only when its clients need changing, then restarts: a Kolibri command
    running beside the Kolibri server can wipe its cache.
- `90-admin-passwords.sh` (#17): the apps' own admin passwords. IIAB gives each app one admin account with a
  password it publishes, and leaves Gitea's and JupyterHub's admin to whoever comes first.
  - The first time the recipe sees an app, also one that's turned off, its admin gets a random password of four
    words joined with hyphens (`files/admin-passwords.py`), unless someone already chose another one. It's
    never changed again after that, unless an admin asks for it on the page below. They're kept in
    `/etc/faya-spot/admin-passwords.json`, for root only, and printed when `install.sh` runs in a terminal.
  - Admins see them in the Admin Console's Passwords tab (`/admin/#Passwords`), which uses the console's own
    sign-in, so there's no second one. The list travels encrypted, as the console's sign-in does. On plain HTTP that stops someone who
    listens in, but not someone who can change the page on its way.
  - Each app has a "Reset password" button, which gives its admin a new random password. That's also how to see a
    password here again after it was changed in the app, since the box can't read a changed one.
  - Munin isn't listed: IIAB makes it an admin password too, but nothing asks for it, and its pages are open.
  - The page's password generator makes a password for changing one by hand. It changes nothing itself.
  - The Admin Console's own account isn't changed. The page warns while its password is a published one.
  - The words are the [Electronic Frontier Foundation's long list](https://www.eff.org/dice) (CC BY 3.0 US).

## Content

`65-content.sh` adds what's on its list and not yet on the box, over 5 GB in all. To choose what a box gets,
copy [`files/content.list`](files/content.list) to `/etc/faya-spot/content.list` on the box and change it there;
the file explains its lines. Anything it can't get, because there's no internet for example, is named, and the
next run tries again. A download that was cut off carries on from where it stopped.

**Without much internet, use a USB drive.** The step looks in a folder named `faya-content` on any drive plugged
in to the box, before it downloads anything. To fill one from a box that has the content already, with the drive
at `/media/usb0`:

```sh
sudo mkdir -p /media/usb0/faya-content
sudo cp /library/zims/content/*.zim /media/usb0/faya-content/
sudo cp -r /library/kolibri/content /media/usb0/faya-content/
```

A drive formatted as FAT32 can't hold files over 4 GB, but none on our list is that big.

**For many boxes,** set up one, then copy its SD card. A box made from a copy can still run the recipe to
catch up. Every copy has the same passwords and keys, so change those on each box.

**When a newer file comes out,** put its size, SHA-256, and address in the list. The step adds it and says the old
one is still there: delete the old one from `/library/zims/content/` and run `sudo iiab-make-kiwix-lib`.

## The box's names

- **`faya.spot` is the box's own name.** `local_vars.example.yml` sets `iiab_hostname: faya` and
  `iiab_domain: spot`, so IIAB itself uses `faya.spot`: the captive portal lists it first, and apps that
  remember their address (Moodle) use it. Set these before installing IIAB; changing them later means
  running IIAB's roles again, and Moodle keeps its old address.
- **On the box's Wi-Fi,** `faya.spot` and `box.lan` both work, and `box.lan` goes on to `faya.spot`.
  Type `faya.spot`: Chrome takes a bare `box.lan` as a search, because `.lan` isn't a real domain ending.
- **On another network** (a home or school network, through the Pi's network cable), neither name works:
  `faya.spot` opens the public help page there (below), not the box.
  Use **`faya.local`** instead, for SSH (`ssh pi@faya.local`) and in a browser (`http://faya.local/`). The
  Pi announces that name itself (mDNS, through IIAB's Avahi), so it works whatever the router, on Windows
  10 and later, macOS, Linux, and most phones. Some routers also give the Pi a name of their own, such as
  `faya.lan`, but the ending depends on the router, and that name in a browser is sent on to `faya.spot`.
  The Pi's address, such as `http://192.168.1.51/`, always works. This only matters for working on a box;
  people use a Faya Spot over its Wi-Fi.

On the internet, away from a box, `faya.spot` is a public [help page](docs/help-page.md) that says how to get to the box. It
must never force HTTPS, which browsers could remember and then not open the box. [`faya.spot/app`](docs/app-page.md) is about the
Android app.

## Testing

Every step is tested on a separate test Raspberry Pi, starting from the known good image described in
[`docs/test-image.md`](docs/test-image.md): restore the image, run `install.sh` twice, then check from a
computer and from a phone on the box's Wi-Fi. Once the recipe works, a second image with it applied saves
time.

The image has no accounts or books to test with. After the recipe, [`tools/test-accounts.py`](tools/test-accounts.py)
makes a coach and five learners in Kolibri, with made-up names and random passwords (one has none), and adds the books and videos
from a folder. It can take them all out again. It's only for test boxes: `install.sh` never runs it, and it refuses
until you say the box is one.

```bash
sudo touch /etc/faya-spot/test-box
sudo tools/test-accounts.py make [folder]
sudo tools/test-accounts.py show
sudo tools/test-accounts.py remove
```

## Test mode

`FAYA_ROOT=/some/folder ./install.sh` writes every file under that folder instead of `/` and restarts
nothing. GitHub uses it to run the recipe twice on Ubuntu on every pull request.

## Using it

On a box with IIAB installed:

```sh
git clone https://github.com/togetherings-org/faya-spot.git
cd faya-spot
sudo ./install.sh
```

## Licence

[MIT](LICENSE), apart from the words that passphrases are made from (`files/passphrase-words.txt`): the top of that file says
where they come from. Internet-in-a-Box and its apps have licences of their own.

---

A project by [Togetherings](https://github.com/togetherings-org), based on [Internet-in-a-Box](https://internet-in-a-box.org/).
