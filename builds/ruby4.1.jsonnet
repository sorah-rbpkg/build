local series = import 'series.libsonnet';

series.ruby(
  '4.1',
  master='master',
  commit='a20fb9d5d37a97d70eb28a2867a7cfa77b999388',
  distros=['noble', 'resolute', 'trixie'],
  test=false,
)
