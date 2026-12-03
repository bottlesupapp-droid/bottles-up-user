/// An organizer writes an event's description as plain text, often pasted from somewhere that used Markdown: lines that start with `* ` (or `- `, or a bullet dot) are lists, and
/// words between `**double stars**` are bold. The page used to show those marks as they were typed. This turns the text into paragraphs, bullets and bold words, so the page can
/// show what the organizer meant. Nothing else is interpreted (no links, no headings), and the words themselves are never changed.
library;

/// A run of words in a paragraph or a bullet, bold or not.
class DescriptionSpan {
  const DescriptionSpan(this.text, {this.bold = false});

  final String text;
  final bool bold;

  @override
  bool operator ==(Object other) => other is DescriptionSpan && other.text == text && other.bold == bold;

  @override
  int get hashCode => Object.hash(text, bold);

  @override
  String toString() => bold ? '**$text**' : text;
}

/// One block of the description: a paragraph (its lines kept as the organizer broke them) or one bullet.
class DescriptionBlock {
  const DescriptionBlock(this.spans, {this.bullet = false});

  final List<DescriptionSpan> spans;
  final bool bullet;

  /// The words with the bold marks removed.
  String get plain => spans.map((s) => s.text).join();

  @override
  bool operator ==(Object other) => other is DescriptionBlock && other.bullet == bullet && _sameSpans(other.spans, spans);

  @override
  int get hashCode => Object.hash(bullet, Object.hashAll(spans));

  @override
  String toString() => '${bullet ? '• ' : ''}${spans.join()}';
}

bool _sameSpans(List<DescriptionSpan> a, List<DescriptionSpan> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

// A list line: a star, a dash or a dot, then a space (or more) and the item. `**Bold** words` start with two stars and no space, so they are not a list line.
final RegExp _bulletLine = RegExp(r'^\s*[*\-•–·]\s+(.*\S.*)$');
// A mark on its own line (an empty list item) says nothing; it is treated as a blank line rather than shown.
final RegExp _loneMark = RegExp(r'^\s*[*\-•–·]\s*$');
final RegExp _boldPair = RegExp(r'\*\*(.+?)\*\*');

/// Splits one line into plain and bold runs. A `**` with no partner is dropped rather than shown.
List<DescriptionSpan> boldSpans(String line) {
  final spans = <DescriptionSpan>[];
  var from = 0;
  void plain(String s) {
    final cleaned = s.replaceAll('**', '');
    if (cleaned.isEmpty) return;
    if (spans.isNotEmpty && !spans.last.bold) {
      spans[spans.length - 1] = DescriptionSpan(spans.last.text + cleaned);
    } else {
      spans.add(DescriptionSpan(cleaned));
    }
  }

  for (final m in _boldPair.allMatches(line)) {
    plain(line.substring(from, m.start));
    final inner = m.group(1)!;
    if (inner.trim().isEmpty) {
      plain(inner);
    } else {
      spans.add(DescriptionSpan(inner, bold: true));
    }
    from = m.end;
  }
  plain(line.substring(from));
  return spans;
}

/// The description as blocks. A blank line ends a paragraph; consecutive plain lines stay in one paragraph (with their line breaks); every list line is its own bullet.
/// Empty or blank text gives no blocks.
List<DescriptionBlock> parseDescription(String text) {
  final blocks = <DescriptionBlock>[];
  final paragraph = <String>[];
  void flush() {
    if (paragraph.isEmpty) return;
    final spans = boldSpans(paragraph.join('\n'));
    if (spans.isNotEmpty) blocks.add(DescriptionBlock(spans));
    paragraph.clear();
  }

  for (final raw in text.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n')) {
    final line = raw.trimRight();
    if (line.trim().isEmpty || _loneMark.hasMatch(line)) {
      flush();
      continue;
    }
    final bullet = _bulletLine.firstMatch(line);
    if (bullet != null) {
      flush();
      final spans = boldSpans(bullet.group(1)!.trim());
      if (spans.isNotEmpty) blocks.add(DescriptionBlock(spans, bullet: true));
    } else {
      paragraph.add(line.trim());
    }
  }
  flush();
  return blocks;
}
