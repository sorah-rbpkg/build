#!/bin/bash
# Upgrades to the built packages through apt from what the published apt repository has.
# FROM=release starts from their published version, FROM=series from ruby-dev of the previous default Ruby.
set -euxo pipefail
: "${SOURCE:?}" "${FROM:?}"
# shellcheck disable=SC1091
. /smoke/lib.sh

# Prints the newest version of package $1 in the published apt repository older than $2.
published_before() {
  local version newest=''
  while read -r version; do
    if dpkg --compare-versions "$version" lt "$2" && dpkg --compare-versions "$version" gt "${newest:-0~~}"; then
      newest="$version"
    fi
  done < <(apt-cache madison "$1" | awk '/cache\.ruby-lang\.org/ { print $3 }')
  echo "$newest"
}

names=()
declare -A versions
while read -r deb; do
  name="$(dpkg-deb -f "$deb" Package)"
  # ruby-all-dev depends on every Ruby ruby_debian_dev.rb supports, which the apt repository may lack for DISTRO.
  [[ "$name" = ruby-all-dev ]] && continue
  names+=("$name")
  versions[$name]="$(dpkg-deb -f "$deb" Version)"
done < <(built_debs)

previous=()
case "$FROM" in
  release)
    for name in "${names[@]}"; do
      version="$(published_before "$name" "${versions[$name]}")"
      if [[ -n "$version" ]]; then
        previous+=("${name}=${version}")
      fi
    done
    ;;
  series)
    case "$SOURCE" in
      # 1:4.1+0nkmi1~noble points at Ruby 4.1.
      ruby-defaults) series="$(sed -e 's/^[0-9]*://' -e 's/+.*//' <<< "${versions[ruby]}")" ;;
      ruby[0-9]*) series="${SOURCE#ruby}" ;;
      *) exit 0 ;;
    esac
    version="$(published_before ruby-dev "1:${series}")"
    if [[ -n "$version" ]]; then
      previous=("ruby=${version}" "libruby=${version}" "ruby-dev=${version}")
    fi
    ;;
esac
if [[ "${#previous[@]}" -eq 0 ]]; then
  echo "::notice::no ${FROM} of ${SOURCE} to upgrade from in ${DISTRO}"
  exit 0
fi
apt-get install -y --no-install-recommends "${previous[@]}" dpkg-dev

mkdir /repo
ln -s /debs /repo/debs
(cd /repo && dpkg-scanpackages -a "$ARCH" debs/ > Packages)
echo 'deb [trusted=yes] file:/repo ./' > /etc/apt/sources.list.d/built.list
apt-get update
apt-get dist-upgrade -y --no-install-recommends
# A new series is not pulled in until ruby-defaults points at it.
apt-get install -y --no-install-recommends "${names[@]}"

audit="$(dpkg --audit)"
[[ -z "$audit" ]]
for name in "${names[@]}"; do
  [[ "$(dpkg-query -W -f '${Version}' "$name")" = "${versions[$name]}" ]]
done
if command -v ruby; then
  ruby -v
fi
