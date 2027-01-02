# The help page at faya.spot

On a box's own Wi-Fi, the box answers `faya.spot`. Anywhere else, such as with mobile data on, `faya.spot` is a public page
that says how to get to the box ([#14](https://github.com/togetherings-org/faya-spot/issues/14)). It's
[`site/index.html`](../site/index.html), one small file with no parts to load, published on GitHub Pages by
[`pages.yml`](../.github/workflows/pages.yml), with the [website](website.md) at `faya.spot/site`. The box doesn't use anything in
`site/` or `website/`.

## Never force HTTPS

**Never make browsers use HTTPS for `faya.spot`.** Browsers can remember it, and the box only has HTTP, so someone who had
opened this page might not be able to open their box afterwards. So:

- **"Enforce HTTPS" stays off** in Settings > Pages. GitHub offers to turn it on: don't. It answers `https://faya.spot` too,
  which is fine.
- **No `Strict-Transport-Security` header,** from GitHub or from anything put in front of it (Cloudflare, for one).
- **Never submit `faya.spot` to the HSTS preload list.**
- Links to the box always start with `http://`.

`tests/help-page.py` checks the page on every pull request. After each publish, `tests/help-page-http.sh` checks what
`faya.spot` really answers. Run it by hand after changing the Pages settings or the DNS: `bash tests/help-page-http.sh`, on
the internet.

## Setting it up

1. In the organization's Settings > Pages, add `faya.spot`, and put the TXT record it gives in Porkbun's DNS.
2. In this repository's Settings > Pages: Source, **GitHub Actions**; custom domain, `faya.spot`; **Enforce HTTPS off**.
3. At Porkbun, delete the two `10.10.10.10` records (the root and `www`). Add an **ALIAS** on the root and a **CNAME** on
   `www`, both to `togetherings-org.github.io`.
4. Run the "Help page" workflow from the Actions tab. Its second job checks that HTTPS isn't forced.
5. On a phone, open `faya.spot` with mobile data on. Then join the box's Wi-Fi, turn off mobile data, and press the button.
   Do it again by typing `faya.spot` instead, in Chrome and in Firefox.

## How it works

- **It looks different from the box's home page on purpose,** so nobody thinks they've arrived.
- **It answers every address** but `/site` and what's under it, so a poster's `faya.spot/kolibri/` gets it too. Nothing forwards: people stay
  on the address they opened, and its button goes back to that address, with everything after a `?` or a `#` (Kolibri and Kiwix put
  the lesson or the article there).
- **The links at its top** lead to the website: "About Faya Spot" always, in the same place, and a second one where the address has
  a page there, such as "About Collections" on `/collections` and everything under it. The list is `about` in its script.
- **Saved copies:** a browser can keep the page for about 10 minutes, and show it again on the box's Wi-Fi. So the button adds
  the time to the address (`?try=...`), which always asks for a new page.
- **It notices a box:** when it opens, and when the connection changes or someone comes back to it, it asks for one small file.
  Opened over HTTP, it asks for IIAB's menu (`/home/menu.json`), and goes to the box if there is one. Opened over HTTPS, it
  can't ask the box, so it asks for its own `/here.txt`: no answer means the phone is off the internet, and it offers the
  button.
- **Without JavaScript,** it shows English and French, one after the other.
- **It must work on old phones:** plain JavaScript from before 2015.
