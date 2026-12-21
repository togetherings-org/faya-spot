# The known good test image

The starting point for every test of the faya-spot recipe on the test Raspberry Pi. The rule: the image holds what IIAB and the hardware need; faya-spot holds what we change, so every test proves the recipe works. See #18.

Each test notes which image it ran on, by file name and SHA-256.

The image is private, kept by the owner and never published: it holds the Pi's SSH host keys, password hashes, IIAB's default passwords, and the owner's SSH key. A public ready-made image, if we make one, would be built separately without them (#18).

## Image 2026-12-17

| | |
| --- | --- |
| File | `faya-test-image-2026-12-17.img.xz` |
| SHA-256 | `6ef80044ca38c96a3a89e86761adc4b4087366eb9d03b29c0c86eadcd87c5502` |
| Size | 5.7 GB compressed (xz), 17.9 GB as an image (shrunk with PiShrink) |
| Made from | a 64 GB SD card, read with Win32 Disk Imager and verified |
| Hardware | Raspberry Pi 4 Model B, 4 GB |

### Operating system

- Raspberry Pi OS Lite (64-bit), reference build of 2026-12-16 (pi-gen `ac7da68`), Debian 13 (trixie)
- Kernel `6.18.65+rpt-rpi-v8`
- Fully updated when the image was made (no updates waiting)
- Set up with Raspberry Pi Imager: hostname `box`, user `pi`, time zone Africa/Freetown, SSH with the owner's public key only, Wi-Fi off (the Pi uses its cable for internet and its Wi-Fi for the hotspot), Raspberry Pi Connect off
- `pi` has passwordless `sudo` (`/etc/sudoers.d/010_pi-nopasswd`), so Claude can run the recipe over SSH

### IIAB

- IIAB 8.3, `iiab/iiab` at `edc87b6ee` (2026-12-17); Admin Console at `593fdf1`
- Installed IIAB's own way: `/etc/iiab/local_vars.yml` put in place first, then IIAB's installer in fast mode (`iiab -f`). It took about 1 hour 20 minutes.
- Started from IIAB's `local_vars_medium.yml`, with the changes below. The full file is `local_vars.example.yml` in this repository.

### Apps

On, from medium:

| App | Why |
| --- | --- |
| Kolibri 0.19.5 | Our games and lessons; Sign in with Kolibri (plans#25); Edugame Hub as a Kolibri plugin (edugame-hub#30) |
| Calibre-Web 0.6.28 (IIAB's copy, `iiab/calibre-web` at `c6ab7a29`) | Books, and later a second instance for videos (talking-pages#20), using our fork |
| Kiwix (kiwix-tools 3.8.2) | Wikipedia and other reference works; Wiki BLAZE uses it |
| Maps (the new IIAB maps) | Browsing maps, and editing maps offline (plans#24). Low-resolution world maps, plus Sierra Leone in full detail (`maps_preset_full_quality_regions`, 200 MB). The old vector maps are off. |
| USB content | Content from USB drives |
| AWStats | Counting visits (lighter than Matomo) |
| Nextcloud | One option for sharing files between phones (plans#27) |
| Sugarizer | Activities for younger children, if we keep it on real boxes |
| Captive portal | Installed in medium; turned on here to test #14 |

On, from large:

| App | Why |
| --- | --- |
| Moodle | Edugame Kit builds games for Moodle; test them and LTI (edugame-kit#50) |
| Munin and vnStat | Light monitoring, to see how the Pi copes and what happens around power cuts (plans#22). vnStat has no page of its own. |

Installed but turned off (`_enabled: False`):

| App | Why |
| --- | --- |
| MediaWiki | For trying WikiFundi (plans#23). Off because IIAB's MediaWiki 1.47.1 shows an error page (its cache folder isn't writable). |
| Internet Archive | Offline copies of public-domain collections. Off because it crashes on start (an error in one of its libraries) and has no web address. |
| JupyterHub | Python notebooks for future coding lessons (plans#6, #7). Off for now; it also timed out on its first start after a reboot. |
| Gitea | Future git and command-line lessons (plans#7). Off for now. |

Turned off from medium: WordPress (nothing planned uses it), Code on the Go (outside our plans), Transmission (only for setting up boxes), and Matomo (AWStats is enough).

Left off: CUPS, Mosquitto, Node-RED, Luanti, and the rest of large. Nominatim map search is off: its small database covers only California, and the full one (67 GB) is bigger than the card. Maps keeps IIAB's small search of world cities.

### Settings

- Hostname `box`, domain `lan` (`box.lan`). Since renamed `faya.spot`: see the restore steps.
- Hotspot `faya.spot` (renamed "Faya Spot" since, see the restore steps), open (no password), country code US, channel 6. The hotspot runs on `ap0` (`wifi_up_down: True`).
- Internet pass-through off (`iiab_gateway_enabled: False`, as in medium). With it off, the box answers every name with `10.10.10.10`, so `faya.spot` already reaches the box on its Wi-Fi.
- Time zone Africa/Freetown
- IIAB admin user: `pi` (`iiab_admin_user: pi`); IIAB's `iiab-admin` user was removed

### Accounts

No passwords are kept in this repository.

| Where | Account | Password |
| --- | --- | --- |
| Linux and the Admin Console (`box.lan/admin`) | `pi` | the owner's throwaway password |
| Kolibri | `Admin` (superuser), in IIAB's facility "Kolibri-in-a-Box" | IIAB's published default |
| Kolibri | coach `fatmata_coach` (Fatmata Kamara); learners `ibrahim` (Ibrahim Sesay), `mariama` (Mariama Bangura), `abu` (Abu Conteh), and `isatu` (Isatu Koroma), all in "Class 1" | random throwaway passwords, kept by the owner outside the repository |
| Calibre-Web | `Admin` | IIAB's published default |
| Moodle, Nextcloud, and the others | IIAB's own admin accounts | IIAB's published defaults |

All the names are made up.

### Content

About 1 GB in all.

- **Kiwix:** Wikipedia's top 100 articles with pictures, `wikipedia_en_100_full_2026-11.zim` (348 MB, checksum checked), plus IIAB's `test.zim`
- **Kolibri:** Blockly Games (308 MB, channel `e409b964366a59219c148f2aaa741f43`) and Sciensation (125 MB, channel `f189d7c505644311a4e62d9f3259e31b`)
- **Calibre-Web:** three public-domain books from Project Gutenberg (Alice's Adventures in Wonderland, The Aesop for Children, and The Jungle Book) and two public-domain NASA videos (STEMonstrations: Moon Phases, and Earth Views from the International Space Station), tagged "Video"
- **Maps:** low-resolution world maps and Sierra Leone in full detail

### Measured

With everything running and the content above: 15 GB of the card used (43 GB free), and about 1.1 GB of the Pi's 3.7 GB memory used.

### Added since the image

Not in the image file: the recipe puts these on a restored card (`65-content.sh`).

- **Kiwix:** Wikipedia for Schools, `wikipedia_en_for-schools_maxi_2026-12.zim` (1.31 GB, 1,313,967,448 bytes; SHA-256 `7383b735c793b40d66b922f74ffcc3942a15e40bcab595d11a69fbdbdfe4b25c`). It has 10,234 articles from SolarSPELL's Wikipedia for Schools list, with pictures, plus SolarSPELL's 36 landing pages as its home page. Built on 2026-12-18 with openZIM's mwoffliner 2.1.1; the release `zim-wikipedia-for-schools-2026-12` has the file, the build command, and the licence. Added on 2026-12-18: copied to `/library/zims/content/`, then `sudo iiab-make-kiwix-lib`. From a computer and a phone on the hotspot, articles opened in about a quarter of a second and a search in under a second. With it, 17 GB of the card is used (42 GB free). It's rebuilt about once a year: see #18.

- **Kiwix:** WikiMed, `wikipedia_en_medicine_maxi_2026-10.zim` (1.86 GB), and Wiktionary with English words only, `wiktionary_en_english-only_nopic_2026-11.zim` (0.93 GB; the release `zim-wiktionary-english-2026-11` has the file, how it was made, and the licence). Added on 2026-12-21.
- **Kolibri:** the Middle School topic of PhET Interactive Simulations (0.81 GB, 80 simulations with their guides and videos; channel `197934f144305350b5820c7c4dd8e194`, topic `f762c4575b5151449c857268c678befe`). Added on 2026-12-21. With all of these, 21 GB of the card is used (37 GB free).

`65-content.sh` adds all of these to a restored card, and checks the image's two Kolibri channels too.

### Known problems in this image

These are IIAB's, not ours; the recipe doesn't fix them.

- MediaWiki and Internet Archive are broken (see above), so they're turned off.
- The home page menu still links the old maps (`en-osm_viewer_v2`) and lists MediaWiki, Internet Archive, and IIAB's test items. The new maps are at `box.lan/maps/`. The home page is #13's job.
- HTTPS (port 443) isn't refused quickly: a browser waits instead of falling back to HTTP (#14).
- Phones with mobile data on send traffic over mobile data, because the hotspot has no internet, so `box.lan` and `10.10.10.10` don't open until mobile data is off (#14).

## Restoring it

1. Check the file: `sha256sum -c faya-test-image-2026-12-17.img.xz.sha256` (in WSL or Git Bash), or compare the hash above with PowerShell's `Get-FileHash`.
2. Write it with Raspberry Pi Imager: Raspberry Pi 4, "Use custom", pick the `.img.xz` file, and the SD card (32 GB or more). Don't add Imager's settings: the image already has them.
3. Boot the Pi with its network cable plugged in. The image keeps its SSH fingerprint, so this PC only needs `ssh-keygen -R box.lan` (or `faya.local`) after using a card that wasn't made from this image.
4. Grow the file system to fill the card (the image was shrunk without PiShrink's first-boot step): `sudo raspi-config nonint do_expand_rootfs`, then reboot.
5. Bring IIAB's settings up to date with [`local_vars.example.yml`](../local_vars.example.yml). Since this image, the box is named `faya.spot`, the Wi-Fi is "Faya Spot", and the captive portal lists `faya.spot`, then `box.lan`. In `/etc/iiab/local_vars.yml`, set `iiab_hostname: faya`, `iiab_domain: spot`, `host_ssid: Faya Spot`, and `captiveportal_alt_hostnames: box.lan`. Then run `cd /opt/iiab/iiab && sudo ./runrole network && sudo ./runrole captiveportal && sudo ./runrole awstats`, and reboot. From then on, the Pi is `faya.local` from home, for SSH and in a browser.
   - Don't run `./runrole 1-prep` for this: tried on 2026-12-18, it rewrote `/etc/iiab/iiab.env` without the network lines and set `STAGE=1`, and the captive portal role then failed. Running `./runrole network` again put the network lines back, and `STAGE=9` had to be put back by hand.
   - Moodle keeps the address it was installed with (`box.lan`). On the test Pi it was changed by hand, as Moodle documents: `$CFG->wwwroot` in `/opt/iiab/moodle/config.php` (the old file kept as `config.php.box-lan`), then `sudo -u www-data php admin/cli/purge_caches.php`. Moodle's replace tool refused, since the new address is longer, so links saved inside Moodle still say `box.lan` (the redirect covers them). The next image, installed with the new names, won't need this.
6. Run the recipe: `sudo ./install.sh` from a copy of this repository.

The test Pi keeps Moodle, Sugarizer, and Munin on (`moodle_enabled`, `sugarizer_enabled`, and `munin_enabled: True`), unlike real boxes, so they can be tested.

**Tested on 2026-12-18:** written to a 512 GB card with Raspberry Pi Imager, then grown to fill it (476 GB, 455 GB free). Everything matched the original: the `faya.spot` hotspot, all the app pages, the Kolibri accounts and channels, the Calibre-Web books and videos, and the Wikipedia ZIM, with no failed services and 0.9 GB of memory used after starting. About 20 minutes later that card started failing writes (I/O errors), and Linux made the system read-only. The card failed, not the image (the cause isn't known yet). Use a card that has passed a full write test, such as H2testw.

## Rebuilding it for a new IIAB release

1. Flash the newest Raspberry Pi OS Lite (64-bit) with Raspberry Pi Imager, with the settings above.
2. Give `pi` passwordless `sudo`.
3. Copy `local_vars.example.yml` (which already says `iiab_admin_user: pi` and names the box `faya.spot`) to `/etc/iiab/local_vars.yml`, and set the hotspot settings there. Run IIAB's installer in fast mode (`curl iiab.io/fast.txt | bash`, then `sudo iiab -f` after each reboot it asks for), and reboot when it's done. (In 2026-12 the installer first ran with `iiab-admin`, and was switched to `pi` afterwards with `sudo ./runrole --reinstall iiab-admin`. Starting with `pi` should give the same result: check it on the next rebuild.)
4. Check every app from a computer and from a phone on the hotspot.
5. Add the content and Kolibri accounts listed above.
6. Shut down, read the card, shrink it with PiShrink (`-s`), compress it with xz, make its SHA-256, test a restore, and add a new section to this file.
