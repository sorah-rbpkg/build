local series = import 'series.libsonnet';

series.ruby(
  '4.1',
  master='next-4.1',
  commit='45541129fbe3b565b2b2d476249e83127e9d457f',
  distros=['noble', 'resolute', 'trixie'],
  proposed=true,
  test=false,
  // ruby/ruby@d76d518b7f
  nightly_drop=['test_gem_credential_store_-run-fake-backends-with-Gem.rub.patch'],
)
