#!/usr/bin/env python3
# faya-spot (github.com/togetherings-org/faya-spot): used by steps/85-home-button.sh.
# Prints an nginx section that serves Nextcloud's pages (/nextcloud/index.php...) as IIAB's Nextcloud
# section does, but asks Nextcloud for them uncompressed, so nginx can add the Home button's script
# and then compress them itself. It's built from IIAB's own section each time the recipe runs, so it
# follows IIAB's changes. Prints nothing if IIAB's section isn't what we expect.
import re
import sys

try:
    lines = open(sys.argv[1]).read().splitlines()
except OSError:
    sys.exit(0)

outer_keep = re.compile(r"^\s*(add_header|gzip\w*|client_max_body_size|fastcgi_buffers|root)\s")
depth = 0
in_nextcloud = False
in_php = False
outer, php = [], []
for line in lines:
    code = line.split("#", 1)[0]
    if not in_nextcloud and re.match(r"^\s*location\s+\^~\s+/nextcloud\s*\{", code):
        in_nextcloud, depth = True, 1
        continue
    if not in_nextcloud:
        continue
    if depth == 1 and re.match(r"^\s*location\s+~.*\(\?:index\|", code):
        in_php = True
    elif depth == 1 and outer_keep.match(code) and code.strip():
        outer.append(code.strip())
    elif depth == 2 and in_php and code.strip() not in ("", "}"):
        php.append(code.strip())
    depth += code.count("{") - code.count("}")
    if depth == 1:
        in_php = False
    if depth == 0:
        break

if not php or not any(l.startswith("fastcgi_pass ") for l in php):
    sys.exit(0)

print("# Nextcloud's pages, served as IIAB's Nextcloud section serves them (copied from it by the recipe),")
print("# but asked for uncompressed so the Home button's script can be added; nginx compresses them.")
print("location ^~ /nextcloud/index.php {")
for l in outer + php:
    print("    " + l)
print('    fastcgi_param HTTP_ACCEPT_ENCODING "";')
print("}")
