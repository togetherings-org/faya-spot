# USB sticks

Plug a USB stick into the box, and a **USB stick** tile appears on the home page, first in Collaborate. People can open the
stick's files, and save their own work to it with **Upload to USB**. This is Internet-in-a-Box's own feature; the recipe
only shows and hides the tile.

- **Pages that are already open** show the tile within a minute, or when someone comes back to them.
- **Everyone on the box's Wi-Fi can see everything on the stick,** including work that others have saved to it. If the stick
  has a folder named `PUBLIC`, they see only what's in that folder, and the work they save stays private.
- **Saved work** goes in a folder for each day, such as `UPLOADS.2026-12-24`.
- **Only one stick at a time** can take people's work.
- **The tile is there whenever the box lists something at `/usb`,** so a drive that stays plugged in keeps it there.

To show the tile all the time, put `FAYA_HOME_PAGE_USB_ALWAYS=yes` in `/etc/faya-spot/settings.conf` and run `install.sh`
again. To take it off the home page, or change the order of the tiles, use the Admin Console's menu editor.
