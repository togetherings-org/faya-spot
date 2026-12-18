# faya-spot

Everything Togetherings adds to a stock [Internet-in-a-Box](https://internet-in-a-box.org/) (IIAB) to make a
Faya box, as one recipe that sets up a box and repairs it after IIAB updates. It adds to IIAB and never edits
IIAB's own files. The name comes from the box's address, `faya.spot`, and is a play on "hotspot".

The plan is in [plans#35](https://github.com/togetherings-org/plans/issues/35).

## How it fits together

1. **IIAB, installed its own way,** with our settings in [`local_vars.example.yml`](local_vars.example.yml):
   which apps to install, the hotspot name (`faya.spot`), and the admin user. Copy it to
   `/etc/iiab/local_vars.yml` before running IIAB's installer.
2. **This recipe,** [`install.sh`](install.sh), run as root on the box afterwards. It runs each of our steps.
   It's safe to run again at any time, and should be run again after every IIAB update to repair anything the
   update undid.

## Steps

Each change is its own small step, so a box can take the ones it wants. Each step has its own switch,
checks before it changes anything, and keeps its files outside IIAB's.

None are written yet. Planned, roughly in order:

- The home page menu: link the new maps and hide what's turned off or only for testing.
- Reaching the box by name ([plans#36](https://github.com/togetherings-org/plans/issues/36)): `faya.spot` on
  the box's own DNS, the box answering as `faya.spot`, HTTPS refused quickly, and Firefox's canary name.
- Power cuts ([plans#22](https://github.com/togetherings-org/plans/issues/22)): fewer writes to the SD card,
  and keeping the right time.
- Sharing between phones ([plans#27](https://github.com/togetherings-org/plans/issues/27)).
- A second Calibre-Web for videos
  ([talking-pages#20](https://github.com/togetherings-org/talking-pages/issues/20)), using our Calibre-Web
  fork.
- Edugame Hub ([edugame-hub#29](https://github.com/togetherings-org/edugame-hub/issues/29),
  [#30](https://github.com/togetherings-org/edugame-hub/issues/30)), and Kolibri's sign-in provider for the
  other programs ([plans#25](https://github.com/togetherings-org/plans/issues/25)).

## Testing

Every step is tested on a separate test Raspberry Pi, starting from the known good image described in
[`docs/test-image.md`](docs/test-image.md): restore the image, run `install.sh` twice, then check from a
computer and from a phone on the box's Wi-Fi. Once the recipe works, a second image with it applied saves
time.

## Using it

On a box with IIAB installed:

```sh
git clone https://github.com/togetherings-org/faya-spot.git
cd faya-spot
sudo ./install.sh
```
