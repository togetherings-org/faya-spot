# faya-spot

Everything Togetherings adds to a stock [Internet-in-a-Box](https://internet-in-a-box.org/) (IIAB) to make a
Faya Spot, as one recipe that sets up a box and repairs it after IIAB updates. It adds to IIAB and never edits
IIAB's own files. The name comes from the box's address, `faya.spot`, and is a play on "hotspot".

The plan is in [#18](https://github.com/togetherings-org/faya-spot/issues/18).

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
- `70-edugame-hub.sh` (edugame-hub#30): the Edugame Hub's Kolibri plugin, from a pinned release's offline
  bundle (`FAYA_EDUGAME_HUB_VERSION`, checked against the release's checksums), with the release's Server
  Games (Wiki BLAZE and Smoke Signals). Wiki BLAZE uses the Wikipedia for Schools file Kiwix already
  serves, unless an administrator chose another on the hub's Setup page. Skipped on boxes without Kolibri.
- `75-calibre-web-books.sh` (#13): IIAB's Calibre-Web is titled "Calibre Books" (the logo text at the
  top of its pages) instead of "Internet in a Box", as a setting (`FAYA_CALIBRE_WEB_BOOKS_TITLE`). Turning it
  off puts back the title it had.
- `80-calibre-web-videos.sh` ([talking-pages#20](https://github.com/togetherings-org/talking-pages/issues/20)):
  a second Calibre-Web at `/videos`, so videos get their own library instead of mixing with the books at
  `/books`. It runs IIAB's installed Calibre-Web a second time, with its own library
  (`/library/calibre-web-videos`), settings, users, port (8084), and session cookie, so people can be signed
  in to both at once. Its admin is "Admin", with a random password kept on the box in
  `/etc/faya-spot/calibre-web-videos-admin`. It needs our [Calibre-Web fork](https://github.com/togetherings-org/calibre-web),
  which `local_vars.example.yml` has IIAB install (`calibreweb_repo_url`); the fork can also sign people in
  with Kolibri or another OpenID Connect provider. Turning the step off keeps the library. Its title is
  "Calibre Videos" (`FAYA_CALIBRE_WEB_VIDEOS_TITLE`).
- `85-home-button.sh` ([#13](https://github.com/togetherings-org/faya-spot/issues/13)): a way back to the
  home page from every app. nginx adds our small script to every page, which draws a "Faya Home" tab at the
  top centre (not inside frames, so not in each Kolibri lesson). Kiwix's library and reader get it too: our nginx
  file asks Kiwix for those two pages uncompressed (the tab's name is `FAYA_HOME_BUTTON_NAME`). Apps with a
  menu also get a link in it, also "Faya Home" by default (`FAYA_HOME_LINK_NAME`): Moodle's top menu (its own setting), Kolibri's side menu (a tiny
  plugin of ours, `files/faya_spot_home`), and Nextcloud's menu, through its official External sites app,
  since Nextcloud compresses its pages so nginx can't add the tab.
- `87-nextcloud-apps.sh` (#13): Nextcloud's apps, with Nextcloud's own commands.
  - Turns off apps that can't work on the box (`FAYA_NEXTCLOUD_HIDE_APPS`): Office, which is only an
    overview page without a document server (Collabora Online or ONLYOFFICE) that IIAB doesn't install.
  - Adds light apps that work offline (`FAYA_NEXTCLOUD_ADD_APPS`): Text, Talk, Notes, Calendar,
    Contacts, Tables, and Forms, from Nextcloud's app store, so the internet is needed the first time.
  - Turns off calls in Talk (`FAYA_NEXTCLOUD_TALK_CALLS`): its chat works over the box's plain HTTP, but
    browsers only allow the camera and microphone on HTTPS pages, so calls would fail.
  - Orders the menu (`FAYA_NEXTCLOUD_APP_ORDER`): Faya Home, Files, Talk, Photos, Notes, Calendar, Contacts,
    Tables, Forms, Activity, and Dashboard. Nextcloud keeps a menu order for each account only, so a
    timer of ours (`files/nextcloud-app-order.php`, every 15 minutes) gives it to new accounts too.
    Accounts that arranged their own menu keep it, and people still land on Files after signing in.

Next, in #18's order of work:

1. The rest of surviving power cuts (plans#22): a pull-the-plug test, and a battery board once the hardware
   is chosen.
2. Sign in with Kolibri ([plans#25](https://github.com/togetherings-org/plans/issues/25)) for both Calibre-Web
   instances.
3. The rest of the Edugame Hub: a Games item on the IIAB home page, and the standalone hub at `/games/` for
   boxes without Kolibri ([edugame-hub#29](https://github.com/togetherings-org/edugame-hub/issues/29),
   [#30](https://github.com/togetherings-org/edugame-hub/issues/30)).
4. A clearer home page ([#13](https://github.com/togetherings-org/faya-spot/issues/13)). Until then, new apps
   get menu items IIAB's own way.
5. Sharing between phones and a local app store
   ([plans#27](https://github.com/togetherings-org/plans/issues/27)).

## The box's names

- **`faya.spot` is the box's own name.** `local_vars.example.yml` sets `iiab_hostname: faya` and
  `iiab_domain: spot`, so IIAB itself uses `faya.spot`: the captive portal lists it first, and apps that
  remember their address (Moodle) use it. Set these before installing IIAB; changing them later means
  running IIAB's roles again, and Moodle keeps its old address (see `docs/test-image.md`).
- **On the box's Wi-Fi,** `faya.spot` and `box.lan` both work, and `box.lan` goes on to `faya.spot`.
  Type `faya.spot`: Chrome takes a bare `box.lan` as a search, because `.lan` isn't a real domain ending.
- **On another network** (a home or school network, through the Pi's network cable), neither name works:
  `faya.spot` leads nowhere, because its public record points to the box's Wi-Fi address, 10.10.10.10.
  Use **`faya.local`** instead, for SSH (`ssh pi@faya.local`) and in a browser (`http://faya.local/`). The
  Pi announces that name itself (mDNS, through IIAB's Avahi), so it works whatever the router, on Windows
  10 and later, macOS, Linux, and most phones. Some routers also give the Pi a name of their own, such as
  `faya.lan`, but the ending depends on the router, and that name in a browser is sent on to `faya.spot`.
  The Pi's address, such as `http://192.168.1.51/`, always works. This only matters for working on a box;
  people use a Faya Spot over its Wi-Fi.

## Testing

Every step is tested on a separate test Raspberry Pi, starting from the known good image described in
[`docs/test-image.md`](docs/test-image.md): restore the image, run `install.sh` twice, then check from a
computer and from a phone on the box's Wi-Fi. Once the recipe works, a second image with it applied saves
time.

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
