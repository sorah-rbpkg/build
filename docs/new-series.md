# Releasing a new Ruby series

How `X.Y.0` leaves preview and becomes the default Ruby. The examples graduate 4.2 while 4.1 is the default; set the variables for the actual series and run every block from this repository, with sorah-rbpkg/ruby, sorah-rbpkg/ruby-defaults and sorah-rbpkg/dockerfiles checked out next to it.

```sh
OLD=4.1 NEW=4.2
DISTROS=(noble resolute trixie)  # distros of builds/ruby$NEW.jsonnet
```

| state      | branch in ruby & ruby-defaults | `builds/`                           | apt suite           | images                              |
|------------|--------------------------------|-------------------------------------|---------------------|-------------------------------------|
| preview    | `next-N.M`                     | `master='next-N.M'`, `proposed=true` | `<distro>-proposed` | `N.M` with `proposed: true`, never `latest` |
| newest     | `master`                       | `master='master'`                   | `<distro>`          | `N.M` and `latest`                  |
| older      | `master-N.M`                   | no `master`                         | `<distro>`          | `N.M`                               |

The order matters. `rubyN.M` must be in `<distro>` before ruby-defaults is promoted, as the promoted `ruby` depends on it. Promoting is the step users notice: from then on, `apt upgrade` moves everyone with `ruby` installed to the new series.

## Before starting

- The preview has been published into `<distro>-proposed`, along with its ruby-defaults.
- No draft of another release waits for `bin/publish`, which otherwise takes it along.
- The checkouts are clean and at `origin`, and the GPG key is unlocked. `bin/publish` and `bin/promote` refuse to start while sorah-rbpkg/dockerfiles has uncommitted changes, so prepare step 7 only when you get there.
- Each distro can build the series. One whose toolchain is too old, as Rust was on jammy and bookworm for 4.1, is left out of `distros` and keeps the older default.
- The new series has every packaging change of the old one. Look through what `master` changed since the two split, and carry over what is missing:

  ```sh
  (cd ../ruby && git fetch origin && git diff $(git merge-base origin/master origin/next-$NEW) origin/master -- debian)
  (cd ../ruby-defaults && git fetch origin && git diff $(git merge-base origin/master origin/next-$NEW) origin/master)
  ```

## 1. Move the branches

`master` becomes the new series and the old one continues on `master-$OLD`. The `ours` merge keeps the tree of `next-$NEW` and only joins the histories, so `master` fast-forwards without a force-push. Do this for both repositories:

```sh
for repo in ruby ruby-defaults; do (
  set -e
  cd ../$repo
  git fetch origin
  git branch --no-track master-$OLD origin/master
  git checkout next-$NEW
  git merge --quiet --ff-only origin/next-$NEW
  git merge --quiet --no-ff -s ours -m "Merge master of $OLD as $NEW becomes master" origin/master
  git diff --quiet origin/next-$NEW HEAD  # the tree must not change
  git checkout master
  git merge --quiet --ff-only origin/master
  git merge --quiet --ff-only next-$NEW
  git push --atomic origin master master-$OLD
); done
```

Continue with step 2 right away. Until it is pushed, `builds/` still pairs the old series with `master`, and a nightly would merge the new packaging into it.

## 2. Update builds/

In one commit, for both `ruby` and `ruby-defaults`:

- `builds/*$OLD.jsonnet`: remove `master='master'`, which leaves the default, `master-$OLD`
- `builds/*$NEW.jsonnet`: `master='master'`, and remove `proposed=true`
- `builds/ruby$NEW.jsonnet`: remove `nightly_drop` entries whose patch has left the branch

```sh
bin/generate
bin/plan --since origin/main  # no targets: none of these fields builds anything
git commit -m "builds: graduate ruby $NEW, $OLD on master-$OLD" builds gen/builds
git push
```

## 3. Import the release

As for [any release](../README.md#releasing-a-new-version). The series is on `master` now, so `bin/import` needs no `--branch`:

```sh
bin/import $NEW.0
bin/check-patches master
```

Expect more follow-up commits than for a patch release, since bundled gems and tests moved since the last preview. For 4.1.0 these were refreshed patches, the symbols file, and tests excluded or given a build dependency. A local build with `DEB_BUILD_OPTIONS=nocheck` finds missing symbols long before CI does.

```sh
bin/import --push $NEW.0
```

## 4. Build

```sh
bin/roll master
git push
```

Wait for every distro, then look at the `upgrade` jobs before approving. A failure there only warns and does not hold back the release, but `upgrade (<arch>, series)` is what users go through at step 6: it installs `ruby-dev` of the previous default Ruby and upgrades to the new one. **Do not go on to step 6 while it fails.**

## 5. Publish rubyN.M

Approve the release jobs together, then:

```sh
bin/publish --repository sorah-rbpkg/ruby
```

`rubyN.M` is now in `<distro>`, and `ruby` is still the old series. The push to sorah-rbpkg/dockerfiles starts an image build whose `N.M` jobs fail until step 7, because they still look in `<distro>-proposed`.

## 6. Promote ruby-defaults

The packages already in `<distro>-proposed` are copied as they are, without a rebuild. Take the version from the changelog of `master`:

```sh
version=$(cd ../ruby-defaults && dpkg-parsechangelog -SVersion)  # 1:4.2+0nkmi1~dist
tags=(${DISTROS[@]/#/debian/$(sed 's/:/%/; s/~dist$//' <<< "$version")_})  # debian/1%4.2+0nkmi1_noble ...
bin/promote --dry-run --repository sorah-rbpkg/ruby-defaults "${tags[@]}"
bin/promote --repository sorah-rbpkg/ruby-defaults "${tags[@]}"
```

Then upgrade from the old series with the live repository, on every distro. Each has to end with `ruby $NEW.0` and print nothing for `dpkg --audit`:

```sh
for image in ubuntu:noble ubuntu:resolute debian:trixie; do
  docker run --rm -e OLD=$OLD -e DEBIAN_FRONTEND=noninteractive -v "$PWD/keys/sorah-ruby.gpg:/key.gpg:ro" $image bash -ec '
    . /etc/os-release
    apt-get update -qq && apt-get install -yqq --no-install-recommends ca-certificates
    echo "deb [signed-by=/key.gpg] https://cache.ruby-lang.org/lab/sorah/deb/ $VERSION_CODENAME main" > /etc/apt/sources.list.d/sorah-ruby.list
    apt-get update -qq
    old=$(apt-cache madison ruby-dev | awk -v v="1:$OLD+" "index(\$3, v) == 1 && !found { print \$3; found = 1 }")
    apt-get install -yqq --no-install-recommends ruby=$old libruby=$old ruby-dev=$old
    ruby -v
    apt-get dist-upgrade -yqq --no-install-recommends
    dpkg --audit
    echo "== $VERSION_CODENAME: $(ruby -v)"' 2>&1 | grep -E '^(ruby|==|E:|dpkg:)| trying to overwrite'
done
```

## 7. Move the images

In sorah-rbpkg/dockerfiles:

- `config.rb`: remove `proposed: true` from the series. Its `default_distro` is the newest Ubuntu LTS; those of older series stay, so that existing tags keep their distro.
- `.github/workflows/build.jsonnet`: set `latest_series` and `latest_default_distro` to match, then run `ruby gen-workflows.rb`
- `README.md`: drop the preview note, and add the series to the nightly list

Pushing it rebuilds every image and moves `latest`. Once the run finishes:

```sh
docker run --rm --pull always ghcr.io/sorah-rbpkg/ruby:latest sh -c 'ruby -v; . /etc/os-release; echo $PRETTY_NAME'
```

## 8. Clean up

Nothing uses `next-$NEW` any more:

```sh
for repo in ruby ruby-defaults; do (cd ../$repo && git branch -D next-$NEW && git push origin --delete next-$NEW); done
```

## When something goes wrong

- **`bin/publish` or `bin/promote` stops halfway**, for example at a locked GPG key: run it again. `bin/publish` skips what is done; `bin/promote` refuses tags it has already released, so leave those out. If only `versions.json` in sorah-rbpkg/dockerfiles is left modified, everything in apt is done: `git restore versions.json` there, then `bin/publish --relay-only`.
- **Upgrades fail after promoting**: fix the package on `master`, add a `-0nkmi2` changelog entry, then roll, approve and publish it. ruby-defaults needs no second promotion. Users whose upgrade stopped halfway recover with `apt update && apt --fix-broken install`.
- **A file conflict between `rubyN.M-dev` packages**: anything outside a versioned path collides, as several series are installed together. For 4.1.0 it was `/usr/lib/ruby-gc`, now `/usr/lib/rubyN.M-gc`.
