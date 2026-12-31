local series = import 'series.libsonnet';

series.ruby(
  '3.4',
  commit='741fca8ea71baced1b51af501299068ca12d19a1',
  distros=['jammy', 'noble', 'resolute', 'bookworm', 'trixie'],
  test=false,
  try=3,
)
