local series = import 'series.libsonnet';

series.ruby(
  '4.0',
  commit='f0cd6ca449d68dcc7400a232977a37e12aae4603',
  distros=['jammy', 'noble', 'resolute', 'bookworm', 'trixie'],
  test=false,
  try=4,
)
