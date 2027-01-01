local series = import 'series.libsonnet';

series.ruby(
  '4.0',
  commit='f0cd6ca449d68dcc7400a232977a37e12aae4603',
  distros=['jammy', 'noble', 'resolute', 'bookworm', 'trixie'],
  test=false,
  try=4,
  // The ruby_4_0 snapshot bundles rdoc 8.2.0, and both patches name rdoc-7.0.4.
  nightly_drop=[
    'rdoc-build-reproducible-documentation.patch',
    'Make-gemspecs-reproducible.patch',
  ],
)
