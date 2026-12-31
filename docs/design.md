# How faya-spot is designed

Why it's made the way it is. The rules for working on it are in [`CLAUDE.md`](../CLAUDE.md).

## After IIAB updates

faya-spot adds to IIAB and never edits IIAB's own files, so an update can't break our changes, only undo some of them. Running `install.sh` again after any IIAB update repairs those.

Changing IIAB's own roles is the owner's decision.

## One Calibre-Web library

Decided on 30 December 2026 ([#61](https://github.com/togetherings-org/faya-spot/issues/61)). Videos had a Calibre-Web of their own from 19 December, because books and videos got mixed up in one. IIAB's Calibre-Web now has a page for each kind, so one is enough: less memory, one sign-in, one admin password, and an ebook and its audiobook in one place.

## Learners need a password

Decided in December 2026 ([plans#25](https://github.com/togetherings-org/plans/issues/25)). IIAB sets Kolibri up as a "formal" school, where learners sign in with only their username, even when they have a password. Kolibri is also the sign-in for the box's other apps, so anyone who knew a learner's username could open that learner's files, books, and email.

- **`71-kolibri-passwords.sh` turns that off once on each box,** and lets learners change their own password. After that, both settings are the school's, in Kolibri under Facility > Settings.
- **Accounts can still be made without a password.** Kolibri then asks the learner to create one at their first sign-in, so nobody has to hand out passwords. Kolibri's own spreadsheet import can't make such accounts, so we'll need a page of our own.
- **Guest access stays on,** for people who only want to look at the lessons.
- **Not enforced by a plugin of ours:** with Kolibri's setting on, Kolibri itself would still accept just a username, so a check of ours could be bypassed.

## New releases of what it installs

The recipe installs one exact release of the Edugame Hub, Kolibri's dark theme, and our BentoPDF build, not whatever is newest, so every box on the same faya-spot has the same tested apps, and repairing a box never updates them by surprise.

Once a day, the **New releases** workflow looks for newer ones. When there are some, it opens one pull request that updates the versions and the CHANGELOG, and keeps it up to date until it's merged. To check right away, use Actions > New releases > Run workflow. It's one workflow here, not one in each of their repositories, because those would each need a stored key that can write to this one.

- **To add a resource,** add a line to `RESOURCES` in `tools/new-releases.py`.
- **It needs a setting:** Settings > Actions > General > "Allow GitHub Actions to create and approve pull requests".
- **Its checks wait for a person:** select "Approve workflows to run" in the pull request.

## Sharing it

- **Versions** are GitHub Releases (a tag, with the files attached), so a box is set up from a known, tested version, not from whatever is newest on `main`. It isn't a package for GitHub Packages or PyPI: nothing installs scripts like these from a package registry.
- **A ready-made disk image** would be several to tens of GB: too big for GitHub Releases (2 GB a file) or GitHub Packages. It would need other hosting, and building again for each update. The plan is for boxes to carry it themselves ([#23](https://github.com/togetherings-org/faya-spot/issues/23)).
- **A public demo** could be set up with the same recipe ([plans#34](https://github.com/togetherings-org/plans/issues/34)).

## The name

Decided in December 2026: the box is called **Faya Spot**, two words, both capitalized, like Faya Games and Faya Digital Skills. It sounds like "fire hotspot" when said aloud.

- **Faya Spot** is the name, in every language ("le Faya Spot" in French).
- **faya.spot**, all lowercase, is only for the address people type.
- **faya-spot** is only for the repository's name, where spaces aren't allowed.
- Not "Fayaspot" (hard to read, especially for people less used to English), "Faya.Spot" (mixes the name and the address), or "Faya-Spot".

**What it names** (decided 30 December 2026): Faya Spot adds to Internet-in-a-Box (IIAB). It isn't a platform of its own.

- **Faya Spot** is everything this recipe adds, and any box running it. **Togetherings** is the organization that makes it.
- **Each box can have any name.** Whoever looks after one can call it "Kenema School Library", with its own logo, or keep Faya Spot.
- **Parts that work on any IIAB have their own names,** such as Front Desk ([#46](https://github.com/togetherings-org/faya-spot/issues/46)). Their READMEs can say "Works on any Internet-in-a-Box. Included in Faya Spot."
- There can be more than one: "each Faya Spot", "set up a Faya Spot".

## The address

Decided 30 December 2026, and not built yet ([#67](https://github.com/togetherings-org/faya-spot/issues/67)). Until then, a new box is `faya.spot`, as the README says.

- **Each box has one main address,** chosen when it's set up. It starts as IIAB's own, `box.lan`.
- **`box.lan` and `faya.spot` always work,** and forward to the main address, even when that's another name, such as `library.lan`.
- **Only one main address,** because browsers treat each address as a separate site, with its own sign-ins and saved games.
- **Posters, messages, and instructions show only the main address.** They add a slash only for an ending that isn't a real one, because browsers may search for it otherwise: `box.lan/`, but `faya.spot`. Not needing the slash is why we chose `faya.spot`.
- **The Wi-Fi name** starts as IIAB's own too, "Internet in a Box".
- **A box that's already set up keeps its address and Wi-Fi name.**
