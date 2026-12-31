local series = import 'series.libsonnet';

series.ruby(
  '4.1',
  master='next-4.1',
  commit='a20fb9d5d37a97d70eb28a2867a7cfa77b999388',
  distros=['noble', 'resolute', 'trixie'],
  test=false,
)
