# The app store for phones

People on a box's Wi-Fi can install Android apps from the box, with no internet ([plans#27](https://github.com/togetherings-org/plans/issues/27)). It's a normal web page at `/apps/` that shows only the apps the box has. People tap one to install it.

- **The apps are unchanged copies from F-Droid,** with their developers' or F-Droid's own signatures.
- **The box is also a mirror of the real F-Droid store,** at `http://faya.spot/fdroid/repo`. It has F-Droid's own signed list, whole and unchanged, and the files for only our apps. People add it once in the F-Droid app, from a button on the page. F-Droid can then update those apps from the box, also on phones that are never online.
- **Online phones get updates from the real store too.** It's built into the F-Droid app.
- **There's no list or signing key of our own** (the owner's decision, December 2026). F-Droid's signature covers its whole list, so a shortened copy would be refused, and a list of our own would need a key to make and keep safe.
- **Later, phones may bring newer versions to a box** through the Faya Spot app ([faya-spot-app#13](https://github.com/togetherings-org/faya-spot-app/issues/13)). That isn't built yet.

## How it works

1. **[`app-store/apps.json`](../app-store/apps.json) is the list of apps,** with the exact versions to carry.
2. **The [App store workflow](../.github/workflows/app-store.yml) collects them.** It checks F-Droid's signature on its list, each app against that list, and who signed each app. It stops if F-Droid's list has a newer version than ours of any app. On `main`, it publishes the apps and the list as a release named `apps-<version>`. On other branches, it only checks, and keeps the result for 14 days (Actions > App store > the run > `faya-spot-apps`).
3. **The recipe installs that release** (`steps/83-app-store.sh`) in `/library/www/faya-spot-apps`, and makes the page from the apps that are there (`files/app-store.py` and `files/app-store-page.html`).

**The list and the apps always change together.** F-Droid offers whatever its list says is newest, so the box must have those files. They come in one release, and the recipe puts them in place in one move.

`/apps/apps.json` on the box lists its apps for programs to read: each one's ID and signer, and each file's version, checksum, oldest Android (`min_sdk`), and kinds of processor (empty means any).

## How the mirror works

This comes from the code of F-Droid 2.0.3, which the box offers, and 2.1.0-alpha1. It isn't tested on a phone yet.

- **F-Droid recognizes the store by its signature,** not its address. When someone adds the box, it sees the same signature as the store it already has, and offers "Add mirror".
- **The button is an Android link that names the F-Droid app** (`intent://fdroid.link/#http://faya.spot/fdroid/repo…`). F-Droid's app doesn't open `fdroidrepo://` links from a web page in either version, and `fdroidrepos://` links always use HTTPS, which a box doesn't have. Typing the address in F-Droid is the other way.
- **It shows the whole store.** Apps that aren't on the box can't be downloaded offline, and the page says so.
- **It ignores a list that isn't newer than its own,** so a box with an old list does no harm, and the box's clock doesn't matter.
- **It tries `f-droid.org` first for the list,** then the other mirrors, which can be about 20. Offline, each has to fail before it reaches the box. How long that takes needs testing.
- **`entry.jar` is the signed part.** It names `index-v2.json`, and smaller files in `diff/` that take a phone from an older list to this one. If one of them is missing, F-Droid gives up instead of trying another mirror, so the box carries them all.
- **Lists are sent compressed** (`gzip_static`), since they're big.

## Changing the apps

Change `app-store/apps.json` in a pull request, and set its `version` to the day's date (a second one on the same day ends in `.2`). When it's merged, the workflow publishes the release by itself, and boxes get it the next time the recipe runs. A box that runs the recipe in the minutes before that says it couldn't download the apps, and keeps the ones it has.

- **Carry the newest version of each app,** for 32-bit and 64-bit phones. The workflow says which ones are missing. If F-Droid gets a newer one just before the merge, nothing is published, and the list needs one more change.
- **`signer` is the certificate an app is signed with.** The workflow stops if it changes, since phones would refuse the update.
- **Pick files for old phones:** one for every kind of phone where there is one, or the 32-bit one first.

The page's words are in `files/app-store-page.html`. Changing them needs no new version.

## Things to know

- **The box offers the full F-Droid app,** not F-Droid Basic, which refuses addresses without HTTPS.
- **Google's developer verification** starts reaching every way of installing apps in 2027. An app whose developer hasn't registered then needs a setting on the phone, with a one-day wait. F-Droid's own copies count only if the developer has added F-Droid's key.

## Not tested yet

- Installing from the page on a real phone, also from the window that opens by itself on joining the Wi-Fi.
- Whether the button adds the box as a mirror, also on a phone that has never been online.
- Whether F-Droid then offers and installs an update from the box with no internet, for an app installed from the page, and how long it takes to give up on the real store's addresses.
- What F-Droid says when someone offline picks an app that the box doesn't have.
