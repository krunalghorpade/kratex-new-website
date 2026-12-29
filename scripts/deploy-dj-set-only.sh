#!/bin/sh
set -eu
# One-off DJ-set-only release. Run only through cPanel Git deployment from a private clone.
repo_root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd -P)
site_root="$repo_root/release/dj-set-only/site"
uapi_bin=/usr/local/cpanel/bin/uapi
[ -x "$uapi_bin" ] || { echo 'cPanel UAPI unavailable; stopped.' >&2; exit 1; }
account_user=$(id -un)
domain_data=$("$uapi_bin" --user="$account_user" --output=json DomainInfo single_domain_data domain=kratex.in)
docroot=$(printf '%s' "$domain_data" | perl -MJSON::PP -0777 -ne 'my $r=decode_json($_); die "Cannot identify kratex.in document root\n" unless $r->{result}{status} && $r->{result}{data}{documentroot}; print $r->{result}{data}{documentroot};')
home_real=$(CDPATH= cd -- "$HOME" && pwd -P)
docroot_real=$(CDPATH= cd -- "$docroot" && pwd -P)
case "$docroot_real" in "$home_real"/*) ;; *) echo 'Unexpected document root; stopped.' >&2; exit 1 ;; esac
case "$repo_root" in "$docroot_real"|"$docroot_real"/*) echo 'Git checkout is inside the public document root; stopped.' >&2; exit 1 ;; esac
case "$docroot_real" in "$repo_root"|"$repo_root"/*) echo 'Document root is inside Git checkout; stopped.' >&2; exit 1 ;; esac
[ -f "$docroot_real/index.html" ] && grep -iq 'kratex' "$docroot_real/index.html" || { echo 'Kratex homepage missing; stopped.' >&2; exit 1; }
check_hash() {
  actual=$(sha256sum "$1" | cut -d ' ' -f 1)
  [ "$actual" = "$2" ] || { echo "Live file changed since review: $1; stopped without publishing." >&2; exit 1; }
}
for file in index.html style.css sitemap.xml; do
  [ -f "$docroot_real/$file" ] && [ ! -L "$docroot_real/$file" ] || { echo "Missing or linked live file: $file; stopped." >&2; exit 1; }
done
for dir in "$docroot_real/dj-sets" "$docroot_real/dj-sets/faktahouse-mexo-pune"; do
  [ ! -L "$dir" ] || { echo "Linked DJ-set directory: $dir; stopped." >&2; exit 1; }
done
[ ! -e "$docroot_real/dj-sets/faktahouse-mexo-pune/index.html" ] && [ ! -L "$docroot_real/dj-sets/faktahouse-mexo-pune/index.html" ] || { echo 'DJ-set page already exists; stopped.' >&2; exit 1; }
check_hash "$docroot_real/index.html" '9370f2771dcbccd7c1c4514d392340a152fa392699b8e7f3d0e596a34d5b7d92'
check_hash "$docroot_real/style.css" 'a71e02e506473ab8e18f73015128a1019ec28bcd1fd0a1717f03bd5de368b7b1'
check_hash "$docroot_real/sitemap.xml" '7b08b302da51079c1f3fa773ce587d07827bed28c2950398c6ec66a08c29c041'
check_hash "$site_root/index.html" 'c9cace67c9ad46069c489772dc0aec3970cc6fe29ceeba0a01424d6f59b46c8a'
check_hash "$site_root/style.css" 'e6060652a570d1c2ff0515892687aa7038df4f7dee9a59e6183c56a80ddafc90'
check_hash "$site_root/sitemap.xml" '4cca17318251cb7ec9531f1d6d28cf3657d45a6d1f23c748f2aba7486e0b6471'
check_hash "$repo_root/dj-sets/faktahouse-mexo-pune/index.html" '06be35213af3498483d7dd17c980991e34cc86748ace916a972226f30762af6b'
backup=$(mktemp -d "$HOME/kratex-dj-set-backup.XXXXXX")
/bin/cp -p "$docroot_real/index.html" "$docroot_real/style.css" "$docroot_real/sitemap.xml" "$backup/"
check_hash "$backup/index.html" '9370f2771dcbccd7c1c4514d392340a152fa392699b8e7f3d0e596a34d5b7d92'
check_hash "$backup/style.css" 'a71e02e506473ab8e18f73015128a1019ec28bcd1fd0a1717f03bd5de368b7b1'
check_hash "$backup/sitemap.xml" '7b08b302da51079c1f3fa773ce587d07827bed28c2950398c6ec66a08c29c041'
printf 'Verified private backup: %s\n' "$backup"
new_page="$docroot_real/dj-sets/faktahouse-mexo-pune/index.html"
stage_index=''
stage_style=''
stage_sitemap=''
started=0
cleanup() {
  status=$?
  trap - EXIT
  if [ "$status" -ne 0 ] && [ "$started" -eq 1 ]; then
    /bin/cp -p "$backup/index.html" "$docroot_real/index.html" || :
    /bin/cp -p "$backup/style.css" "$docroot_real/style.css" || :
    /bin/cp -p "$backup/sitemap.xml" "$docroot_real/sitemap.xml" || :
    /bin/rm -f "$new_page" || :
    echo "Release failed; original files restored from $backup" >&2
  fi
  [ -z "$stage_index" ] || /bin/rm -f "$stage_index"
  [ -z "$stage_style" ] || /bin/rm -f "$stage_style"
  [ -z "$stage_sitemap" ] || /bin/rm -f "$stage_sitemap"
  exit "$status"
}
trap cleanup EXIT
stage_index=$(mktemp "$docroot_real/.kratex-dj-index.XXXXXX")
stage_style=$(mktemp "$docroot_real/.kratex-dj-style.XXXXXX")
stage_sitemap=$(mktemp "$docroot_real/.kratex-dj-sitemap.XXXXXX")
/bin/cp -p "$site_root/index.html" "$stage_index"
/bin/cp -p "$site_root/style.css" "$stage_style"
/bin/cp -p "$site_root/sitemap.xml" "$stage_sitemap"
/bin/mkdir -p "$docroot_real/dj-sets/faktahouse-mexo-pune"
started=1
/bin/cp -p "$repo_root/dj-sets/faktahouse-mexo-pune/index.html" "$new_page"
/bin/mv -f "$stage_style" "$docroot_real/style.css"
/bin/mv -f "$stage_sitemap" "$docroot_real/sitemap.xml"
/bin/mv -f "$stage_index" "$docroot_real/index.html"
printf 'Published only index.html, style.css, sitemap.xml, and dj-sets/faktahouse-mexo-pune/index.html.\n'
