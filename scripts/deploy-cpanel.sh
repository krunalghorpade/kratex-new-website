#!/bin/sh
set -eu

repo_root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd -P)
uapi_bin=/usr/local/cpanel/bin/uapi
if [ ! -x "$uapi_bin" ]; then
  echo 'cPanel UAPI is unavailable; refusing to guess the site document root.' >&2
  exit 1
fi

account_user=$(id -un)
domain_data=$("$uapi_bin" --user="$account_user" --output=json DomainInfo single_domain_data domain=kratex.in)
docroot=$(printf '%s' "$domain_data" | perl -MJSON::PP -0777 -ne '
  my $response = decode_json($_);
  die "cPanel could not identify the kratex.in document root\n"
    unless $response->{result}{status}
      && $response->{result}{data}{documentroot};
  print $response->{result}{data}{documentroot};
')

home_real=$(CDPATH= cd -- "$HOME" && pwd -P)
docroot_real=$(CDPATH= cd -- "$docroot" && pwd -P)
case "$docroot_real" in
  "$home_real"/*) ;;
  *) echo 'Document root is outside the cPanel home; refusing to deploy.' >&2; exit 1 ;;
esac
case "$docroot_real" in
  "$repo_root"|"$repo_root"/*) echo 'Document root is inside the Git checkout; refusing to deploy.' >&2; exit 1 ;;
esac
if [ ! -f "$docroot_real/index.html" ] || ! grep -iq 'kratex' "$docroot_real/index.html"; then
  echo 'Document root does not contain the existing Kratex site; refusing to deploy.' >&2
  exit 1
fi

for entry in index.html style.css mobile.css script.js settings.json socials.json robots.txt sitemap.xml llms.txt .htaccess assets about book faktahouse dj-sets house-music-dj-india marathi-dj marathi-house-music-pioneer global-marathi-dj; do
  if [ ! -e "$repo_root/$entry" ]; then
    echo "Missing public file: $entry" >&2
    exit 1
  fi
done
for entry in index.html style.css mobile.css script.js settings.json socials.json robots.txt sitemap.xml llms.txt .htaccess assets about book faktahouse dj-sets house-music-dj-india marathi-dj marathi-house-music-pioneer global-marathi-dj; do
  /bin/cp -R "$repo_root/$entry" "$docroot_real/"
done
printf 'Published Kratex site to %s\n' "$docroot_real"
