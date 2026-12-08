local series = import 'series.libsonnet';

series.ruby(
  '4.1',
  master='next-4.1',
  commit='7ed122e233268c7ba05ebe8c1fcc53dec862db87',
  distros=['noble', 'resolute', 'trixie'],
  proposed=true,
  test=false,
  // ruby/ruby@d76d518b7f
  nightly_drop=['test_gem_credential_store_-run-fake-backends-with-Gem.rub.patch'],
)
