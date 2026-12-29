# The app store for phones

People on a box's Wi-Fi can install Android apps from the box, with no internet ([plans#27](https://github.com/togetherings-org/plans/issues/27)). It's a normal web page at `/apps/` that shows only the apps the box has. People tap one to install it.

- **The apps are unchanged copies from F-Droid,** with their developers' or F-Droid's own signatures.
- **Online phones get updates from the real F-Droid store.** It's built into the F-Droid app, which the page offers too. They're the same files with the same signatures, so Android accepts them as updates.
- **There's no F-Droid repository on the box** (the owner's decision, December 2026). F-Droid's signature covers its whole list, so a shortened copy would be refused, and a list of our own would need a signing key to make and keep safe.
- **Later, phones may bring newer versions to a box** through the Faya Spot app ([faya-spot-app#13](https://github.com/togetherings-org/faya-spot-app/issues/13)). That isn't built yet.

## How it works

1. **[`app-store/apps.json`](../app-store/apps.json) is the list of apps,** with the exact versions to carry.
2. **The [App store workflow](../.github/workflows/app-store.yml) collects them.** It checks F-Droid's signature on its list, each app against that list, and who signed each app. On `main`, it publishes them as a release named `apps-<version>`. On other branches, it only checks, and keeps the result for 14 days (Actions > App store > the run > `faya-spot-apps`).
3. **The recipe installs that release** (`steps/83-app-store.sh`) in `/library/www/faya-spot-apps`, and makes the page from the apps that are there (`files/app-store.py` and `files/app-store-page.html`).

`/apps/apps.json` on the box lists its apps for programs to read: each one's ID and signer, and each file's version, checksum, oldest Android (`min_sdk`), and kinds of processor (empty means any).

## Changing the apps

Change `app-store/apps.json` in a pull request, and set its `version` to the day's date (a second one on the same day ends in `.2`). When it's merged, the workflow publishes the release by itself, and boxes get it the next time the recipe runs. A box that runs the recipe in the minutes before that says it couldn't download the apps, and keeps the ones it has.

- **`signer` is the certificate an app is signed with.** The workflow stops if it changes, since phones would refuse the update.
- **Pick files for old phones:** one for every kind of phone where there is one, or the 32-bit one first.

The page's words are in `files/app-store-page.html`. Changing them needs no new version.

## Things to know

- **The box offers the full F-Droid app,** not F-Droid Basic.
- **Google's developer verification** starts reaching every way of installing apps in 2027. An app whose developer hasn't registered then needs a setting on the phone, with a one-day wait. F-Droid's own copies count only if the developer has added F-Droid's key.

## Not tested yet

- Installing from the page on a real phone, also from the window that opens by itself on joining the Wi-Fi.
- Whether the F-Droid app offers updates for apps that were installed from the page. The page says that it can.
