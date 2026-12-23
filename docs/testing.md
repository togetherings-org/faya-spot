# How we test

What we test on, and why. [`test-image.md`](test-image.md) describes the test image itself, and how to restore it. What's still to test is in the issues.

## On a real Raspberry Pi

A test Pi on a home network tests what a virtual machine can't:

- speed on the real hardware and SD card;
- the Wi-Fi hotspot, the `box.lan` and `faya.spot` addresses, and the captive portal, on real phones ([#14](https://github.com/togetherings-org/faya-spot/issues/14));
- power cuts and restarts ([plans#22](https://github.com/togetherings-org/plans/issues/22));
- sharing between phones ([plans#27](https://github.com/togetherings-org/plans/issues/27)), and IIAB's own updates.

It's always a separate Pi, never a box people are using, with an image of its SD card in a known good state, so it can be reset in minutes after a test breaks something.

**Changes reach it only through this repository,** never by hand, so every test checks the recipe itself and fixes come back here. Exploring is the exception. Sign-in is with an SSH key, not a password.

## What goes in the test image

The image holds what IIAB and the hardware need. faya-spot holds what we change, so every test proves the recipe works.

- **In it:** the operating system with its updates, IIAB with all the apps we want, installed IIAB's own way, and the box's basic settings (its name, hotspot, time zone, and admin account). It also has the owner's SSH key.
- **Left out, as the recipe's job:** everything the steps add, such as the videos' Calibre-Web, Edugame Hub, the DNS settings, the content, and any accounts the recipe makes. Making the image before the recipe runs also keeps the recipe's passwords out of it.
- **No test accounts:** a separate script makes them, never the recipe ([#17](https://github.com/togetherings-org/faya-spot/issues/17)).
- **Private.** A public image is a separate one, with the recipe applied ([#23](https://github.com/togetherings-org/faya-spot/issues/23)).
- **Checked** in a browser from a computer, and from a phone on the box's Wi-Fi, before it's made, and restored once to prove it works.
- **Kept small:** Win32 Disk Imager copies the whole card, so a 32 or 64 GB card keeps images quick to make and restore.
- **Written down** in `test-image.md`: date, OS and IIAB versions, apps, content, settings, and accounts (no passwords), so it can be built again for a new IIAB release. Each test says which image it ran on.

An older image stays until the new one has passed.

## How a Claude session reaches the test Pi

A Claude session in the cloud can't reach a home network, so it goes through a computer on the same network:

1. **Claude Code on that computer (most reliable):** it can reach the Pi with `ssh`, run commands, read logs, change files, and test pages with `curl`, with the owner approving actions.
2. **A chat linked to that computer through the Claude desktop app:** a shell limited to connected folders. Whether it can reach the Pi with `ssh` is untested.
3. **A browser on that computer** (the desktop app's built-in browser, or Claude in Chrome): checks pages as learners see them, but can't change the setup.

Claude asks before anything that deletes data or can't be undone, and passwords never go in a chat.

## On GitHub

Every pull request checks the scripts and runs the recipe twice in test mode on Ubuntu. That catches broken scripts early. The Pi is for real testing before a release.
