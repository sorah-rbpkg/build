local series = import 'series.libsonnet';

series.ruby(
  '4.1',
  master='master',
  commit='7131213809c1f0824a59b1f0eca3b40c33f961bd',
  distros=['noble', 'resolute', 'trixie'],
  test=false,
)
