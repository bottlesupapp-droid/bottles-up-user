import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Screens that have moved to the design write no hue of their own: every colour is a token (`context.bu.*`) or comes from the theme, so a screen cannot
// drift from the design (or from the light look, later). The list of folders grows as each phase lands; a screen that must keep a hue goes in
// [allowed] with the reason.
final _hues = RegExp(r'Colors\.(red|green|orange|blue|amber|yellow|grey|gray|purple|teal|pink|indigo|cyan|white|black\b)');
final _fonts = RegExp(r'GoogleFonts\.');

const _moved = [
  'lib/features/auth',
  'lib/features/splash',
  'lib/shared',
  'lib/features/discover',
  'lib/features/tables',
  'lib/features/bookings_site',
  'lib/features/tickets_site',
  'lib/features/split',
  'lib/core/ui/bu_kit.dart',
  'lib/theme',
];

/// file:fragment -> why it keeps its hue.
const _allowed = <String, String>{
  'lib/shared/widgets/loading_indicator.dart:Colors.black54': 'the dimmed scrim behind a full-screen spinner: a shade, not a hue',
  'lib/shared/widgets/flyer.dart:Colors.black': 'a flyer is looked at on black, and shaded behind: shades, not hues',
  'lib/shared/widgets/flyer.dart:Colors.white': 'the close button and the zoom hint sit on that black',
  'lib/theme/app_theme.dart:Colors.black': 'the shadow and the scrim of a sheet: shades, not hues',
  'lib/theme/app_theme.dart:Colors.white': 'a switch\'s thumb is white in both looks',
  'lib/features/tables/widgets/venue_card.dart:Colors.black': 'the dark pill over a venue\'s picture: it has to read over any photo, in either look',
  'lib/features/tables/widgets/venue_card.dart:Colors.white': 'the text of that pill',
  'lib/features/tables/widgets/floor_plan.dart:Colors.white': 'a table\'s label sits over the venue\'s own floor-plan picture, whatever its colours',
  'lib/features/tickets_site/widgets/ticket_qr.dart:Colors.white': 'a QR code must be dark on white to be scanned at the door, in either look',
};

Iterable<File> _dartFiles(String path) {
  final type = FileSystemEntity.typeSync(path);
  if (type == FileSystemEntityType.file) return [File(path)];
  return Directory(path).listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart') && !f.path.endsWith('.g.dart') && !f.path.endsWith('.freezed.dart'));
}

void main() {
  test('screens that have moved to the design write no hue of their own and download no font', () {
    final found = <String>[];
    for (final root in _moved) {
      for (final file in _dartFiles(root)) {
        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i];
          if (line.trimLeft().startsWith('//')) continue;
          final hue = _hues.firstMatch(line);
          final permitted = _allowed.keys.any((k) => k.split(':').first == file.path && line.contains(k.split(':').last));
          if (hue != null && !permitted) {
            found.add('${file.path}:${i + 1}: ${line.trim()}');
          }
          if (_fonts.hasMatch(line)) found.add('${file.path}:${i + 1}: ${line.trim()}');
        }
      }
    }
    expect(found, isEmpty, reason: 'use context.bu.<token> (or the theme) instead:\n${found.join('\n')}');
  });

  test('the folders listed are all still there (a rename must not silently drop a screen from the check)', () {
    for (final path in _moved) {
      expect(FileSystemEntity.typeSync(path), isNot(FileSystemEntityType.notFound), reason: path);
    }
  });
}
