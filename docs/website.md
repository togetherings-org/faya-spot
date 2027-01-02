# The website at faya.spot/site

`faya.spot/site` is about Faya Spot and the projects that are part of it ([#77](https://github.com/togetherings-org/faya-spot/issues/77)).
It looks like [faya.games](https://faya.games/), with the same menu and layout, in Faya Spot's colors.

**The root belongs to the box, and `/site` belongs to the website.** Everywhere else on `faya.spot` is the
[connection page](help-page.md), and nothing forwards: people stay on the address they typed, so it opens the box's own page once
they're on its Wi-Fi.

| Address | What's there |
|---|---|
| `/site/` | The main page |
| `/site/app/` and `/site/app/privacy/` | The Android app, and its privacy policy ([`app-page.md`](app-page.md)) |
| `/site/guide/` | Setting up a box, and looking after it. It links to the README until the page in [#40](https://github.com/togetherings-org/faya-spot/issues/40) is built, and the guide for whoever looks after a box ([#51](https://github.com/togetherings-org/faya-spot/issues/51)) isn't written yet |
| `/site/about/` | Why we make it, what it's built on, the licenses, and privacy |
| `/site/front-desk/`, `/site/collections/`, `/site/downloads/` | The parts of a Faya Spot |
| `/site/kolibri-dark-theme/`, `/site/calibre-web/`, `/site/bentopdf/` | Projects that other servers can use too |
| `/site/plans/` | What's planned, in English, from the issues of these projects |

French is at `/site/fr/`, then the same names.

## Changing it

- **Words:** each page's own are in [`website/pages/en/`](../website/pages/en/) and [`website/pages/fr/`](../website/pages/fr/). Both have
  the same parts and links in the same order, so change them together. The names, and what pages share, are in
  [`website/site.json`](../website/site.json).
- **Colors and layout:** [`website/site.css`](../website/site.css).
- **A project's own header color:** `colors` in `site.json` names a class in `site.css`, with its colors in light and in dark. Front Desk has
  the same blue as Edugame at faya.games.
- **A new page:** add it to `pages` in `site.json`, with a file for each language. `menu` puts it in the menu (`last`: after Plans), and `group` gives it a
  card on the main page. If boxes have a page at the same address, add it to `about` in the connection page's script too.

```bash
python3 tools/build-site.py -o _site   # writes everything that's published, except the plans page
python3 tests/website.py               # checks the pages, links, and colors
```

GitHub runs these on every pull request, and tries every page in a browser (`tests/website-browser.py`), on a phone and on a computer,
in light and dark. The pictures it takes are under **Artifacts** on the run's page for a week.

## Counting visits

The pages under `/site` are counted with GoatCounter, without cookies, in the same account as faya.games. There, each one starts with
`/faya.spot`, such as `/faya.spot/site/guide/`. The code is the organization's `GOATCOUNTER_CODE` variable: without it, nothing is counted.
The connection page and the app's privacy policy never are.

## The plans page

`/site/plans/` is made by [togetherings-org/plans](https://github.com/togetherings-org/plans), from the same issues as
[faya.games/plans](https://faya.games/plans/). `roadmap.json` there says which projects are on which page. It takes its menu, footer, and
colors from `site/shared.json`, which `tools/build-site.py` writes.

[`pages.yml`](../.github/workflows/pages.yml) builds it with the rest of the site. It runs again when an issue in any of our repositories
changes (the plans repository sends `plans-changed`), and once a day.

## Rules

- **Never force HTTPS,** here or anywhere on `faya.spot` ([`help-page.md`](help-page.md)). Links to a box or to the connection page
  always start with `http://`. Links to `/site` can start with `https://`.
- **No service worker.** It could stop a browser from going back to HTTP when the box refuses HTTPS.
- **Nothing loads from another site,** but the visit counter.
- **Without JavaScript,** every page still works, with its menu open.
- **The menu's drop-downs,** our websites and the languages, are the same on faya.games and togetherings.org, and so is their part of
  `site.css`. Change all three together.

**On a box's own Wi-Fi,** `/site` goes to the box, which has no such page.
