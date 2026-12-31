// Reports the symbols a nightly build adds or drops against the release's symbols files, from the diffs
// dpkg-gensymbols writes to BUILD_LOG.
const fs = require('fs');

// Each diff starts at its "--- debian/<package>.symbols[.<arch>] (...)" line and runs as long as its lines do.
const parse = (log) => {
  const diffs = [];
  let diff = null;
  for (const line of log.split('\n')) {
    const start = line.match(/^--- debian\/(\S+?)\.symbols(?:\.\S+)? \(/);
    if (start) {
      diff = { pkg: start[1], lines: [line], missing: [], added: [] };
      diffs.push(diff);
      continue;
    }
    if (!diff) continue;
    if (!/^(\+\+\+ |@@ |[ +-])/.test(line)) {
      diff = null;
      continue;
    }
    diff.lines.push(line);
    const missing = line.match(/^\+#MISSING: [^#]*# (\S+)/);
    if (missing) {
      diff.missing.push(missing[1]);
    } else if (/^\+ \S/.test(line)) {
      diff.added.push(line.slice(2).split(' ')[0]);
    }
  }
  return diffs;
};

module.exports = async ({ core }) => {
  const { SOURCE, DISTRO, ARCH, BRANCH, BUILD_LOG } = process.env;
  // The build may have failed before it began logging.
  if (!fs.existsSync(BUILD_LOG)) return;

  const diffs = parse(fs.readFileSync(BUILD_LOG, 'utf8'));
  for (const { pkg, missing, added, lines } of diffs) {
    const title = `${SOURCE} ${DISTRO} ${ARCH}: debian/${pkg}.symbols`;
    if (missing.length) {
      core.error(`${missing.length} symbols disappeared: ${missing.join(' ')}`, { title });
    }
    if (added.length) {
      core.warning(`${added.length} new symbols: ${added.join(' ')}`, { title });
    }
    await core.summary
      .addHeading(title, 3)
      .addRaw(`The release from ${BRANCH} needs debian/${pkg}.symbols to match.`, true)
      .addCodeBlock(lines.join('\n'), 'diff')
      .write();
  }
};
