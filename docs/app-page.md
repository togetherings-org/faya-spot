# The app's page at faya.spot/app

`faya.spot/app` is a public page about [the Android app](https://github.com/togetherings-org/faya-spot-app), and `faya.spot/app/privacy` is
the app's privacy policy, which Google Play asks for. They're [`site/app/index.html`](../site/app/index.html) and
[`site/app/privacy/index.html`](../site/app/privacy/index.html), published with the [help page](help-page.md) by the same workflow. Every
other address at `faya.spot` still gets the help page.

They follow the help page's rules: **never force HTTPS,** one small file each with nothing to load, in English and French, plain
JavaScript from before 2015, and both languages shown when there's no JavaScript. `tests/app-page.py` checks them on every pull request.

**On a box's own Wi-Fi,** `faya.spot/app` goes to the box, which has no such page yet
([#49](https://github.com/togetherings-org/faya-spot/issues/49)).

## When the app has a release

In `site/app/index.html`, replace each `<div class="soon">...</div>` (one for each language) with a link to the release:

```html
<a class="go" href="https://github.com/togetherings-org/faya-spot-app/releases/latest">Download the app</a>
```

```html
<a class="go" href="https://github.com/togetherings-org/faya-spot-app/releases/latest">Télécharger l'application</a>
```

Then take the `.soon` rules out of the page's styles. The help page could link here from then on.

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
policy, the app's name, how long data is kept, and a link to the policy inside the app. Its address, `faya.spot/app/privacy/`, must keep
working.
