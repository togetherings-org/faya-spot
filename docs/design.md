# How faya-spot is designed

Why it's made the way it is. The rules for working on it are in [`CLAUDE.md`](../CLAUDE.md).

## After IIAB updates

faya-spot adds to IIAB and never edits IIAB's own files, so an update can't break our changes, only undo some of them. Running `install.sh` again after any IIAB update repairs those.

The two Calibre-Webs (books and videos) share one install, so:

- the videos' unit says `PartOf=` IIAB's Calibre-Web service, so systemd restarts it whenever IIAB restarts its own. Otherwise it would keep running old code, or fail once its files are replaced;
- its files and nginx section stay out of IIAB's folders and files.

Changing IIAB's own roles, for example to support two Calibre-Webs, is the owner's decision.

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

In use:

- "Connect to the Faya Spot Wi-Fi, then open **faya.spot**."
- There can be more than one: "each Faya Spot", "set up a Faya Spot".
- The Wi-Fi network's name can be **Faya Spot** too (spaces are fine in Wi-Fi names on phones).
