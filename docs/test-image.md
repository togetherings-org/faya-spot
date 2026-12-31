# The known good test image

The starting point for every test of the faya-spot recipe on the test Raspberry Pi. The rule: the image holds what IIAB and the hardware need; faya-spot holds what we change, so every test proves the recipe works. How we test, and what goes in the image, is in [`testing.md`](testing.md).

Each test notes which image it ran on, by file name and SHA-256.

The image is private, kept by the owner and never published: it holds the Pi's SSH host keys, password hashes, IIAB's default passwords, and the owner's SSH key. A public ready-made image would be built separately without them, with the recipe applied (#23).

## Image 2026-12-22

A new box, just after IIAB's installer finished and before the recipe has run. It has no content and no test accounts.

| | |
| --- | --- |
| File | `faya-test-image-2026-12-22.img.xz` |
| SHA-256 | `75ef458da5767742e8ae52d5fdd289b60c9cbbb86f277d299e84af453e7d3af8` |
| Size | 4.2 GB compressed (xz), 16.2 GB as an image (shrunk with PiShrink) |
| Made from | a 64 GB SD card, read with Win32 Disk Imager |
| Hardware | Raspberry Pi 4 Model B, 4 GB |

### Operating system

- Raspberry Pi OS Lite (64-bit), reference build of 2026-12-18, Debian 13 (trixie)
- Kernel `6.18.65+rpt-rpi-v8`
- Set up with Raspberry Pi Imager: hostname `faya`, user `pi`, time zone Africa/Freetown, SSH with the owner's public key only, Wi-Fi off (the Pi uses its cable for internet and its Wi-Fi for the hotspot), Raspberry Pi Connect off
- `pi` has passwordless `sudo`, so Claude can run the recipe over SSH

### IIAB

- IIAB 8.3, `iiab/iiab` at `19e791912`; Admin Console at `593fdf1`
- Installed IIAB's own way: `/etc/iiab/local_vars.yml` put in place first, then IIAB's installer in fast mode (`iiab -f`). It took 1 hour 19 minutes, with no failures.
- The settings are [`local_vars.example.yml`](../local_vars.example.yml), except that Moodle, Sugarizer, and Munin are on (`moodle_enabled`, `sugarizer_enabled`, and `munin_enabled: True`), so they can be tested.
- The Wi-Fi was changed from 19 to 24 devices after the install, IIAB's own way: the two settings, then `sudo ./runrole --reinstall firmware`, `sudo ./iiab-network`, and a restart. A new box gets it during the install.

### Apps

On:

| App | Why |
| --- | --- |
| Kolibri 0.19.5 | Our games and lessons; Sign in with Kolibri (plans#25); Edugame Hub as a Kolibri plugin (edugame-hub#30) |
| Calibre-Web (our fork, `togetherings-org/calibre-web` at `8228215f`) | Books, videos, and audio. This copy is from before its pages for each, so update it after restoring the image: `cd /opt/iiab/iiab && sudo ./runrole --reinstall calibre-web` |
| Kiwix (kiwix-tools 3.8.2) | Wikipedia and other reference works; Wiki BLAZE uses it |
| Maps | Browsing maps, and editing maps offline (plans#24). Low-detail world map and a search of world cities. |
| USB content | Content from USB drives |
| AWStats | Counting visits |
| Nextcloud 35.0.4 | One option for sharing files between phones (plans#27) |
| Captive portal | The page phones open when they join the Wi-Fi (#14) |
| Moodle | Edugame Kit builds games for Moodle; test them and LTI (edugame-kit#50). Off on real boxes. |
| Sugarizer | Activities for younger children. Off on real boxes. |
| Munin and vnStat | Light monitoring. Munin is off on real boxes. vnStat has no page of its own. |

Installed but turned off (`_enabled: False`): MediaWiki (plans#23), JupyterHub (plans#6, #7), and Gitea (plans#7).

Left out: Internet Archive, which crashes on start (#24), WordPress, Code on the Go, Transmission, Matomo, CUPS, Mosquitto, Node-RED, Luanti, and the rest of IIAB's large set. Nominatim map search is off too: its full database (67 GB) is bigger than the card.

### Settings

- The box's name is `faya.spot`. On the wired network, it's `faya.local`.
- Hotspot "Faya Spot", open (no password), country code US, channel 6, for up to 24 devices (`rpi3bplus_rpi4_wifi_firmware: 24`). It runs on `wlan0`, and the box gets the internet by cable only (`wifi_up_down: False`).
- Internet pass-through off (`iiab_gateway_enabled: False`)
- Time zone Africa/Freetown
- IIAB admin user: `pi` (`iiab_admin_user: pi`)

### Accounts

No passwords are kept in this repository.

| Where | Account | Password |
| --- | --- | --- |
| Linux and the Admin Console (`faya.spot/admin`) | `pi` | the owner's throwaway password |
| Kolibri | `Admin` (superuser), in IIAB's facility "Kolibri-in-a-Box" | IIAB's published default |
| Calibre-Web, Moodle, Nextcloud, and the others | IIAB's own admin accounts | IIAB's published defaults |

### Content

None, except what IIAB installs by itself: the low-detail world map (301 MB) and Kiwix's tiny `test.zim`. The recipe adds the Kiwix and Kolibri content (`65-content.sh`).

### Checked

On 2026-12-22 and 23, after a restart: all 12 app pages open (AWStats, Admin Console, Calibre-Web, home, Kiwix, Kolibri, Maps, Moodle, Munin, Nextcloud, Sugarizer, and USB content), no failed services, no card errors, and 13 GB of the card used. A phone joined the hotspot and opened the pages. Not tested: 24 devices at once.

### Known problems in this image

These are IIAB's, not ours.

- `rpi-resize-swap-file.service` can fail at start because it runs twice. It does no harm: the swap file is already on.
- The kernel log says "Firmware rejected country setting", but the hotspot works.

## Restoring it

1. Check the file: `sha256sum -c faya-test-image-2026-12-22.img.xz.sha256` (in WSL or Git Bash), or compare the hash above with PowerShell's `Get-FileHash`.
2. Write it with Raspberry Pi Imager: Raspberry Pi 4, "Use custom", pick the `.img.xz` file, and the SD card (32 GB or more, and one that has passed a full write test, such as H2testw). Don't add Imager's settings: the image already has them.
3. Start the Pi with its network cable plugged in. The image keeps its SSH fingerprint, so a computer only needs `ssh-keygen -R faya.local` after using a card that wasn't made from this image.
4. Grow the file system to fill the card (the image was shrunk without PiShrink's first-boot step): `sudo raspi-config nonint do_expand_rootfs`, then restart.
5. Run the recipe: `sudo ./install.sh` from a copy of this repository.

**Restore tested on 2026-12-23,** on a 64 GB card: it started with every service running, step 4 grew the file system to 59 GB, and the recipe then ran twice (129 changes in 27 minutes, then none). After a restart, every app opened.

## Rebuilding it for a new IIAB release

1. Flash the newest Raspberry Pi OS Lite (64-bit) with Raspberry Pi Imager, with the settings above.
2. Give `pi` passwordless `sudo`.
3. Copy `local_vars.example.yml` to `/etc/iiab/local_vars.yml`, and turn on Moodle, Sugarizer, and Munin there. Run IIAB's installer in fast mode (`curl iiab.io/fast.txt | bash`, then `sudo iiab -f` after each restart it asks for), and restart when it's done.
4. Check every app from a computer, and from a phone on the hotspot.
5. Run `sudo touch /.expand-rootfs`, so IIAB grows the file system by itself when a restored card first starts (not tested yet). Then shut down, read the card, shrink it with PiShrink (`-s`), compress it with xz, make its SHA-256, test a restore, and add a new section to this file.

## Earlier image: 2026-12-17

`faya-test-image-2026-12-17.img.xz`, SHA-256 `6ef80044ca38c96a3a89e86761adc4b4087366eb9d03b29c0c86eadcd87c5502`. It was made with the names the box had before (`box.lan`), IIAB's own Calibre-Web, test accounts, and sample content, so it needs extra steps after a restore. They're in [this file as it was in version 0.1.0](https://github.com/togetherings-org/faya-spot/blob/v0.1.0/docs/test-image.md). Kept until the new image has passed its tests.
