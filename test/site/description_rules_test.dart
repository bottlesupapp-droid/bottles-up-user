import 'package:bottles_up_user/site/rules/description_rules.dart';
import 'package:flutter_test/flutter_test.dart';

List<String> shown(String text) => [for (final b in parseDescription(text)) b.toString()];

void main() {
  group('parseDescription', () {
    test('plain text is one paragraph, as written', () {
      expect(shown('A big night out.'), ['A big night out.']);
    });

    test('empty or blank text gives nothing', () {
      expect(parseDescription(''), isEmpty);
      expect(parseDescription('  \n \n'), isEmpty);
    });

    test('a line that starts with a star, a dash or a dot is a bullet, and the mark is gone', () {
      expect(shown('* One\n- Two\n• Three\n– Four\n·  Five'), ['• One', '• Two', '• Three', '• Four', '• Five']);
      expect(parseDescription('* One').single.bullet, isTrue);
    });

    test('a blank line ends a paragraph; lines without a blank line between stay together', () {
      expect(shown('First line\nsecond line\n\nNext paragraph'), ['First line\nsecond line', 'Next paragraph']);
    });

    test('a list in the middle of paragraphs splits them', () {
      expect(shown('What to expect\n* Music\n* Food\nSee you there'), ['What to expect', '• Music', '• Food', 'See you there']);
    });

    test('words between double stars are bold and the stars are gone', () {
      final b = parseDescription('Doors at **9pm** sharp').single;
      expect(b.spans, [const DescriptionSpan('Doors at '), const DescriptionSpan('9pm', bold: true), const DescriptionSpan(' sharp')]);
      expect(b.plain, 'Doors at 9pm sharp');
    });

    test('a line that starts with bold words is not a bullet', () {
      final b = parseDescription('**Dress code** smart casual').single;
      expect(b.bullet, isFalse);
      expect(b.spans.first, const DescriptionSpan('Dress code', bold: true));
    });

    test('a bullet can have bold words', () {
      final b = parseDescription('* **Free** coat check').single;
      expect(b.bullet, isTrue);
      expect(b.spans, [const DescriptionSpan('Free', bold: true), const DescriptionSpan(' coat check')]);
    });

    test('a double star with no partner is dropped, a single star in the middle of words stays', () {
      expect(shown('Open **late'), ['Open late']);
      expect(shown('Price 5* only'), ['Price 5* only']);
      expect(shown('****'), isEmpty);
    });

    test('a bullet mark with nothing after it is not shown', () {
      expect(shown('* \nHello'), ['Hello']);
      expect(shown('Before\n*\nAfter'), ['Before', 'After']);
    });

    test('Windows and old Mac line endings are read like new lines', () {
      expect(shown('* One\r\n* Two\r\rEnd'), ['• One', '• Two', 'End']);
    });

    test('the words themselves are never changed', () {
      const text = 'Doors 9pm · Cover \$20 — ages 19+ (ID required)';
      expect(shown(text), [text]);
    });
  });
}
