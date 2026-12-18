import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/widget_previews.dart';
import 'package:material_ui/material_ui.dart';

import '../../../preview_shell.dart';
import '../../demo_kit.dart';

const _spellings = {
  'en': WordListSpelling(
    {
      'a',
      'and',
      'beside',
      'breakfast',
      'by',
      'garden',
      'in',
      'is',
      'it',
      'of', //
      'quiet', 'rooms', 'sea', 'served', 'the', 'until', 'with',
    },
    suggestions: {
      'Queit': ['Quiet', 'Quit'],
      'breakfst': ['breakfast', 'breakfasts'],
      'Breakfst': ['Breakfast', 'Breakfasts'],
    },
  ),
  'fr': WordListSpelling(
    {
      'au', 'bord', 'calmes', 'chambres', 'dans', 'de', 'des', 'est', //
      'jardin', 'jusqu’à', 'la', 'le', 'les', 'mer', 'petit-déjeuner',
      'servi',
    },
    suggestions: {
      'calme': ['calmes'],
      'jardain': ['jardin', 'jardins'],
    },
  ),
};

Future<Spelling?> _spellingOf(String language) async => _spellings[language];

/// The spell check of text fields: a wavy line under the words the
/// language's dictionary does not take, and the likely spellings on a
/// right-click.
class SpellCheckDemo extends StatefulWidget {
  @Preview(name: 'Spell check', wrapper: adminUiPreview)
  const SpellCheckDemo({super.key});

  @override
  State<SpellCheckDemo> createState() => _SpellCheckDemoState();
}

class _SpellCheckDemoState extends State<SpellCheckDemo> {
  final _scope = LocalScope();
  late final _title = _scope.translated('title');
  late final _summary = _scope.translated('summary');
  late final _slug = _scope.translated('slug');
  final _headline = SpellingTextController(text: 'Breakfst by the sea');
  Set<String> _visible = {'en', 'fr'};

  @override
  void initState() {
    super.initState();
    _title.lane('en').set('Queit rooms by the sea');
    _title.lane('fr').set('Chambres calmes au bord de la mer');
    _summary
        .lane('en')
        .set('Lumora is a garden, and breakfst is served in it.');
    _summary
        .lane('fr')
        .set('Chambres de Lumora, petit-déjeuner servi dans le jardain.');
    _slug.lane('en').set('queit-rooms');
    _slug.lane('fr').set('chambres-calmes');
  }

  @override
  void dispose() {
    _headline.dispose();
    _scope.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SpellingScope(
    spelling: _spellingOf,
    child: LangScope(
      locales: const [
        LocaleInfo(code: 'en', native: 'English', status: LocaleStatus.source),
        LocaleInfo(
          code: 'fr',
          native: 'Français',
          status: LocaleStatus.translated,
        ),
      ],
      visibleLocales: _visible,
      sourceLocale: 'en',
      activeLocale: 'en',
      onVisibleLocalesChanged: (next) => setState(() => _visible = next),
      child: DemoPage(
        maxWidth: 560,
        children: [
          Field(
            _title,
            label: 'Title',
            description: 'Right-click an underlined word for its spellings.',
          ),
          const SizedBox(height: 24),
          Field(
            _summary,
            label: 'Summary',
            description:
                'Lumora is in no dictionary: the French takes it from the '
                'English, the text it translates.',
            minLines: 2,
            maxLines: null,
          ),
          const SizedBox(height: 24),
          Field(
            _slug,
            label: 'Slug',
            description: 'Not prose, so not checked.',
            spellCheck: false,
          ),
          const SizedBox(height: 24),
          LabeledField(
            label: 'Headline',
            description: "A text field of the app's own, in a SpellCheck.",
            child: LaneLanguage(
              code: 'en',
              child: SpellCheck(
                controller: _headline,
                builder: (context, menu) => TextField(
                  controller: _headline,
                  style: context.type.heading,
                  decoration: const InputDecoration.collapsed(
                    hintText: 'Headline',
                  ),
                  contextMenuBuilder: menu,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
