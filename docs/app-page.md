# The app's page at faya.spot/site/app

`faya.spot/site/app` is the [website](website.md)'s page about
[the Android app](https://github.com/togetherings-org/faya-spot-app), and `faya.spot/site/app/privacy` is the app's privacy policy, which
Google Play asks for. Before January 2027, they were at `faya.spot/app`, which now gets the [connection page](help-page.md), like every
address that belongs to the box.

- **The app's page:** [`website/pages/en/app.html`](../website/pages/en/app.html) and
  [`website/pages/fr/app.html`](../website/pages/fr/app.html).
- **The privacy policy:** [`site/site/app/privacy/index.html`](../site/site/app/privacy/index.html), one small file in both languages with
  nothing to load. `tests/app-page.py` checks it on every pull request.

**Never force HTTPS** on either (`help-page.md`).

## When the app has a release

In each language's page, replace the whole `<div class="note soon">...</div>` with a link to the release:

```html
<p><a class="button" href="https://github.com/togetherings-org/faya-spot-app/releases/latest">Download the app</a></p>
```

```html
<p><a class="button" href="https://github.com/togetherings-org/faya-spot-app/releases/latest">Télécharger l'application</a></p>
```

## The privacy policy

It speaks for the owner, so **only the owner approves a change to it.** It has to match what the app does, so check it again before
each release of the app, above all when these change:

- **Permissions** (`AndroidManifest.xml`).
- **What the app keeps** on the phone, and whether Android backs it up.
- **What goes over the internet.** To find a box, the app asks the phone's Wi-Fi for `/home/menu.json` at `faya.spot`. On a Wi-Fi with the
  internet, that reaches this public site on GitHub Pages, so the policy says what GitHub gets.
- **Android's web view,** which checks addresses with Google Safe Browsing, and sends usage data if the person shares it with Google. An app
  can turn both off in its manifest ([Android's page](https://developer.android.com/develop/ui/views/layout/webapps/managing-webview)). The policy
  can lose that part if ours does.

**The contact** is `privacy@faya.games`, once in each language. If it changes, keep the old address working for a while.

[Google Play's rules](https://support.google.com/googleplay/android-developer/answer/10144311) also ask for a way to contact us in the
policy, the app's name, how long data is kept, and a link to the policy inside the app. Its address, `faya.spot/site/app/privacy/`, must keep
working.
