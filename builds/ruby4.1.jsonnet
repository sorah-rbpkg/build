local series = import 'series.libsonnet';

series.ruby(
  '4.1',
  master='next-4.1',
  commit='8d9d23567a116a75f81d449b8daf9e6cf84a2b52',
  distros=['noble', 'resolute', 'trixie'],
  test=false,
)
