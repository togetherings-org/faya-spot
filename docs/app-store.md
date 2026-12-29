# The app store for phones

People on a box's Wi-Fi can install Android apps from the box, with no internet ([plans#27](https://github.com/togetherings-org/plans/issues/27)). There are two ways, with the same apps:

- **A download page** at `/apps/`, for any browser.
- **An F-Droid repository** at `http://faya.spot/fdroid/repo`. People add it once to the F-Droid app, which then finds updates whenever the phone is on a box's Wi-Fi.

**Every box carries the same store.** It's made here, in one place, by the [App store workflow](../.github/workflows/app-store.yml), and published as a release named `apps-<date>`. All boxes have the same address, so they need the same key: F-Droid refuses a repository it knows when it's suddenly signed by another key, and a phone may visit more than one box.

**The recipe installs one exact release** (`steps/83-app-store.sh`). After a new one is published, change the date in that step and in `settings.example.conf`, in a pull request: the New releases workflow doesn't look for these.

## Changing the apps

The list is [`app-store/apps.json`](../app-store/apps.json). Add an app or change a version there, in a pull request. When it's merged, the workflow makes and publishes the new store by itself.

- **Apps are copied unchanged from F-Droid.** The workflow checks F-Droid's signature on its list, then each app against that list. So a phone can also update an app from F-Droid's own repository when it's online.
- **`signer` is the certificate an app is signed with.** The workflow stops if it changes, since phones would refuse the update.
- **Pick files for old phones:** one for every kind of phone where there is one, or the 32-bit one first.
- **On a branch, the workflow signs with a test key** and keeps the result for 14 days (Actions > App store > the run > `app-store-test-key`). Don't put that on a real box: phones that add it would refuse the real one.

The page's words are in [`app-store/page.html`](../app-store/page.html).

## The signing key

F-Droid trusts the key it saw when someone added the repository. The key is in GitHub's secrets, so nobody has to sign each update by hand (the owner's decision, December 2026).

- **Only the job "Sign and publish" can read it, and only on `main`.** It's in an environment named `app-store`, not with the repository's other secrets, so a workflow changed on another branch can't get it. That job runs only our own script and Ubuntu's tools.
- **`app-store/fingerprint.txt` says which key it must be.** It isn't secret. The workflow refuses to sign with another key.
- **If the key is lost,** everyone who added the repository has to remove it from F-Droid and add it again. Apps they installed keep working.
- **If someone steals it,** they could offer phones bad apps, if they could also pretend to be a box. They couldn't replace an app that's already installed, because Android checks each app's own signature. Make a new key, and tell people to add the repository again.

### Making it, once

The owner does this, so nobody else ever sees the key.

1. Run `bash app-store/make-key.sh FOLDER`, with a folder outside this repository. It makes `faya-spot-app-store-key.pem`, and shows its fingerprint.
2. On GitHub, open this repository's Settings > Environments, and select **New environment**. Name it `app-store`.
3. Under **Deployment branches and tags**, choose **Selected branches and tags**, and add `main`.
4. Under **Environment secrets**, add `APP_STORE_KEY`, and paste the whole file, from the first `-----BEGIN` to the last line.
5. Keep the file in two safe places, such as a password manager and a USB stick. GitHub never shows a secret again.
6. Put the fingerprint in `app-store/fingerprint.txt`, in a pull request.

## Things to know

These come from the code of F-Droid 2.0.3, and aren't tested on a phone yet.

- **The full F-Droid app works with plain HTTP, and F-Droid Basic doesn't.** The box offers the full one.
- **F-Droid 2 has no link for a repository on plain HTTP.** `fdroidrepos://` links always use HTTPS, and `fdroidrepo://` links stopped working. So the page's button uses an Android link that names the F-Droid app, and the page has the address and a QR code too.
- **A box's wrong clock does no harm.** The list's date comes from the workflow, and F-Droid only checks that a new list is newer than the last one.
- **Google's developer verification** starts reaching every way of installing apps in 2027. An app whose developer hasn't registered then needs a setting on the phone, with a one-day wait. F-Droid's own copies count only if the developer has added F-Droid's key.
