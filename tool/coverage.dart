// Reads coverage/lcov.info after `flutter test --coverage` and checks that
// every file under lib/ is exercised by the tests.
//
//   dart run tool/coverage.dart [--min=<percent>] [--per-file=<percent>]
//
// Prints a per-file table (lowest first) and exits non-zero when a lib file
// is missing from the report, a file is under --per-file, or the total is
// under --min.
import 'dart:io';

void main(List<String> args) {
  double arg(String name, double fallback) {
    final a = args.where((a) => a.startsWith('--$name=')).firstOrNull;
    return a == null ? fallback : double.parse(a.split('=').last);
  }

  final minTotal = arg('min', 0);
  final minFile = arg('per-file', 0);

  final lcov = File('coverage/lcov.info');
  if (!lcov.existsSync()) {
    stderr.writeln('coverage/lcov.info not found — run `flutter test --coverage` first.');
    exit(2);
  }

  final hits = <String, (int, int)>{};
  String? file;
  var found = 0, hit = 0;
  for (final line in lcov.readAsLinesSync()) {
    if (line.startsWith('SF:')) {
      file = line.substring(3).replaceAll(r'\', '/');
      final i = file.indexOf('lib/');
      if (i > 0) file = file.substring(i);
      found = 0;
      hit = 0;
    } else if (line.startsWith('DA:')) {
      found++;
      if (!line.endsWith(',0')) hit++;
    } else if (line == 'end_of_record' && file != null) {
      hits[file] = (hit, found);
    }
  }

  final libFiles = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .map((f) => f.path.replaceAll(r'\', '/'))
      .where((p) => p.endsWith('.dart') && !p.endsWith('.g.dart'))
      .toList()
    ..sort();

  final missing = libFiles.where((f) => !hits.containsKey(f)).toList();
  final rows = [
    for (final f in libFiles)
      if (hits[f] case (final h, final n)) (f, h, n, n == 0 ? 100.0 : h * 100 / n),
  ]..sort((a, b) => a.$4.compareTo(b.$4));

  var totalHit = 0, totalFound = 0;
  stdout.writeln('Coverage per file (lowest first):');
  for (final (f, h, n, pct) in rows) {
    totalHit += h;
    totalFound += n;
    stdout.writeln('${pct.toStringAsFixed(1).padLeft(6)}%  ${'$h/$n'.padLeft(9)}  $f');
  }
  final total = totalFound == 0 ? 0.0 : totalHit * 100 / totalFound;
  stdout.writeln('\nTotal: ${total.toStringAsFixed(1)}% ($totalHit/$totalFound lines) across ${rows.length} files');

  var failed = false;
  if (missing.isNotEmpty) {
    failed = true;
    stderr.writeln('\nNot covered by any test (add a test that imports it):');
    for (final f in missing) {
      stderr.writeln('  $f');
    }
  }
  final low = rows.where((r) => r.$4 < minFile).toList();
  if (low.isNotEmpty) {
    failed = true;
    stderr.writeln('\nFiles under ${minFile.toStringAsFixed(0)}% line coverage:');
    for (final r in low) {
      stderr.writeln('  ${r.$4.toStringAsFixed(1)}%  ${r.$1}');
    }
  }
  if (total < minTotal) {
    failed = true;
    stderr.writeln('\nTotal coverage ${total.toStringAsFixed(1)}% is under the ${minTotal.toStringAsFixed(0)}% minimum.');
  }
  exit(failed ? 1 : 0);
}
