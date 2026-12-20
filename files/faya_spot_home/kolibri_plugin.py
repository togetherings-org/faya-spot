"""A link back to the Faya Spot home page in Kolibri's side menu (#13).

Kolibri builds menu entries with its JavaScript build tools; like the Edugame Hub plugin, this
ships a small hand-written script (static/faya_spot_home.side_nav/) and the build-info file Kolibri
looks for (build/faya_spot_home.side_nav_stats.json), so it needs no build step. The link's name
and address are in link.json, written by faya-spot's recipe. If a future Kolibri changes how menu
entries work, the script does nothing.

It also tells the Faya Home tab on other programs' pages who is signed in to Kolibri, and signs
out of Kolibri from there (urls.py), since Kolibri's own session address needs a token those pages
can't read.
"""

import json
import os

from kolibri.core.hooks import NavigationHook
from kolibri.plugins import KolibriPluginBase
from kolibri.plugins.hooks import register_hook


class FayaSpotHome(KolibriPluginBase):
    """Faya Spot: a link back to the box's home page."""

    untranslated_view_urls = "urls"

    @property
    def url_slug(self):
        return "faya-spot/"


@register_hook
class HomeNavItem(NavigationHook):
    bundle_id = "side_nav"

    @property
    def plugin_data(self):
        link = {"label": "Faya Home", "url": "/home/"}
        try:
            with open(os.path.join(os.path.dirname(__file__), "link.json")) as f:
                link.update(json.load(f))
        except (OSError, ValueError):
            pass
        return link
