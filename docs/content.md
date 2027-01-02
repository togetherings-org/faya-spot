# Where the content comes from

What the recipe's content step (`65-content.sh`) puts on a box, how each file was made, and why. The step's own list is [`files/content.list`](../files/content.list), and the README's Content section says how to change it. English only for now, to keep it small: French options are in [#20](https://github.com/togetherings-org/faya-spot/issues/20).

Besides the files below, the list has two Kolibri channels: Blockly Games and Sciensation.

## Other reference content

All three were tested on the test Pi (2026-12-21), about 3.6 GB together.

- **WikiMed with pictures (1.9 GB):** `wikipedia_en_medicine_maxi_2026-10.zim` from Kiwix's library. Under 1% of its articles are in Wikipedia for Schools.
- **Wiktionary, English words only (0.9 GB):** `wiktionary_en_english-only_nopic_2026-11.zim`, trimmed from Kiwix's 14.9 GB file with [wiktionary-zim-trimmer](https://codeberg.org/tomekb234/wiktionary-zim-trimmer) 2.0.0 (`languages = ["English", "Translingual"]`, no `referenced_languages`, no categories, no full-text index). 21 minutes with the Windows build; the Linux build in WSL was far slower reading the file from the Windows drive. Looking up a word works; searching inside definitions doesn't, because that needs the full-text index (`-f`, which makes the file bigger). SHA-256: `64bc3ab023439322388d84ec77f5c332608cc383fed518d56710e2529dfe96a3`.
- **PhET in Kolibri, Middle School only (0.8 GB, 80 simulations with their guides and videos):** `kolibri manage importcontent --node_ids f762c4575b5151449c857268c678befe network 197934f144305350b5820c7c4dd8e194`, after importing the channel itself.

## Wikipedia for Schools

There was no ready-made file of the Wikipedia for Schools articles, and full English Wikipedia is too big for a 64 GB card. So we built one, with openZIM's mwoffliner, from the list in edugame-hub (`games/wiki-blaze/lists/wikipedia-for-schools.txt`). Kiwix serves it, and Wiki Blaze plays on it.

**The file:** `wikipedia_en_for-schools_maxi_2026-12.zim`, 1.31 GB (1,313,967,448 bytes), built in December 2026, with pictures. It has 10,234 articles, and SolarSPELL's 36 Wikipedia for Schools landing pages as its home page. Pages open in about 0.25 seconds on a phone on the box's Wi-Fi.

- **The list:** edugame-hub#33 tidied it to 10,234 titles, one for each article and each under the article's own title (deleted articles, repeats, and redirects removed). The record of every change, for SolarSPELL, is the owner's document "Changes to SolarSPELL's Wikipedia for Schools list".
- **Rebuilding (about once a year):** mwoffliner 2.1.1 in Docker (`ghcr.io/openzim/mwoffliner`), with the landing pages followed by the list as its page list; the full command is in the release notes. It took about 12 hours on the owner's PC, mostly downloading pictures; Wikipedia's speed is the limit, not the PC. A stopped build starts again from the beginning. The build files stay on the owner's PC, outside every repository.
- **Changes for the next build,** and openZIM's own version of this file, are in [#28](https://github.com/togetherings-org/faya-spot/issues/28).
- **Articles it doesn't have, and should:** [`wikipedia-for-schools-missing.csv`](wikipedia-for-schools-missing.csv) lists 9,552, by priority (1 is add first, 2 add next, 3 good to have) and subject, with the sources that name each one. [#82](https://github.com/togetherings-org/faya-spot/issues/82) has the summary, the sources, and how they were ranked. "Check title" marks the ones whose exact Wikipedia title wasn't confirmed.

### Where it's kept

- **Not in git:** GitHub refuses files over 100 MB, and Git LFS's free allowance is too small for a file people download.
- **In a faya-spot release of its own,** `zim-wikipedia-for-schools-2026-12`, separate from the recipe's versions. GitHub's limit for a release file is 2 GB, and storage and downloads are free. The release notes say what's in it, when it was built, the command, and its licence (Wikipedia's text is CC BY-SA 4.0; each picture has its own free licence, and mwoffliner keeps the credits in the file). The recipe downloads it from there.
- **Best in the long term: openZIM** (their `zim-requests` repository; the owner files it, since it's outside the organization). Kiwix's library would host it, every IIAB box could install it from the Admin Console, and openZIM can build it again regularly.
