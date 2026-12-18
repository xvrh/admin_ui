import 'package:admin_ui/src/common/ui/spelling.dart';
import 'package:flutter/services.dart' show TextRange;
import 'package:flutter_test/flutter_test.dart';

const _french = WordListSpelling({
  'votre',
  'commande',
  'a',
  'été',
  'expédiée',
  'suivez',
  'la',
  'dans',
  'contactez',
  'assistance',
  'aujourd’hui',
  'e-mail',
  'adresse',
  'avec',
  'achat',
  'connectez',
  'vous',
  'pour',
  'finaliser',
});

List<String> _words(String text, {String accepted = ''}) => [
  for (final range in misspellings(
    _french,
    spellingWords(text),
    accepted: spellingWords(accepted),
  ))
    range.textInside(text),
];

List<String> _found(String text) => [
  for (final (:word, :start, :end) in spellingWords(text)) ...[
    word,
    if (text.substring(start, end) != word) 'not at $start',
  ],
];

void main() {
  group('spellingWords', () {
    test('finds words in any script, with their hyphens and apostrophes', () {
      expect(_found('L’été, peut-être: Ελλάδα 東京 don\'t'), [
        'L’été',
        'peut-être',
        'Ελλάδα',
        '東京',
        "don't",
      ]);
    });

    test('leaves out numbers, codes and what a digit touches', () {
      expect(_found('24 mp3 files, B2B, v2, snake_case, _private'), ['files']);
    });

    test('leaves out web and email addresses, what follows kept in place', () {
      expect(
        _found(
          'See https://example.com/a-page, www.example.com or '
          'write to team@example.com today',
        ),
        ['See', 'or', 'write', 'to', 'today'],
      );
    });
  });

  group('misspellings', () {
    test('finds the words a spelling does not take, where they are', () {
      const text = 'Votre commande a été expédié.';
      expect(misspellings(_french, spellingWords(text)), [
        const TextRange(start: 21, end: 28),
      ]);
    });

    test('takes a word the accepted text has, such as a brand name', () {
      const text = 'Suivez-la dans Lumora.';
      expect(_words(text), ['Lumora']);
      expect(_words(text, accepted: 'Track it in Lumora.'), isEmpty);
    });

    test('reads apostrophes, elision and hyphens as a reader would', () {
      expect(
        _words(
          "Aujourd'hui, contactez l’assistance avec votre adresse e-mail. "
          'Connectez-vous pour finaliser l’achat.',
        ),
        isEmpty,
      );
      expect(_words('Connectez-vouz'), ['Connectez-vouz']);
    });
  });

  group('followEdit', () {
    const paiment = TextRange(start: 3, end: 10);
    const confirmmation = TextRange(start: 14, end: 27);
    const before = 'Le paiment et confirmmation.';

    test('keeps a range before the change and moves one after it', () {
      expect(
        followEdit(
          [paiment, confirmmation],
          before,
          'Le paiment est et confirmmation.',
        ),
        [paiment, const TextRange(start: 18, end: 31)],
      );
    });

    test('drops a range the change touches', () {
      expect(
        followEdit(
          [paiment, confirmmation],
          before,
          'Le paiement et confirmmation.',
        ),
        [const TextRange(start: 15, end: 28)],
      );
      expect(
        followEdit([paiment], before, 'Le paimentt et confirmmation.'),
        isEmpty,
      );
    });

    test('is the same ranges when nothing changed', () {
      final ranges = [paiment];
      expect(followEdit(ranges, before, before), same(ranges));
    });
  });
}
