import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:relay_player/data/xtream/category_groups.dart';
import 'package:relay_player/data/xtream/xtream_account_store.dart';
import 'package:relay_player/data/xtream/xtream_client.dart';
import 'package:relay_player/features/advanced_sources/hidden_words_controller.dart';
import 'package:relay_player/features/advanced_sources/xtream_controller.dart';
import 'package:relay_player/features/whats_on/whats_on_controller.dart';

/// How far What's on looks for a channel (#50): the categories the person
/// chose, and the rest of the top-level groups those belong to, never
/// further. Names are made up (CLAUDE.md §1).
void main() {
  XtreamCategory cat(String id, String name) =>
      XtreamCategory(id: id, name: name);

  final all = [
    cat('1', 'USA'),
    cat('2', 'USA ➾ News'),
    cat('3', 'USA ➾ Movie'),
    cat('4', 'USA ➾ Sports'),
    cat('5', 'Canada'),
    cat('6', 'Canada ➾ News'),
    cat('7', 'Germany'),
    cat('8', 'Germany ➾ News'),
    cat('9', 'Oddity'),
  ];

  group('categoriesInChosenGroups', () {
    test('picking one USA category reaches the rest of USA and no further', () {
      expect(categoriesInChosenGroups(all, {'2'}), ['1', '3', '4']);
    });

    test('two groups chosen: both are followed, and nothing else', () {
      expect(
        categoriesInChosenGroups(all, {'2', '6'}),
        unorderedEquals(['1', '3', '4', '5']),
      );
    });

    test('nothing chosen means nothing is reached (opt-in, §4.1)', () {
      expect(categoriesInChosenGroups(all, const {}), isEmpty);
    });

    test('the catch-all group is never followed', () {
      // "Oddity" shares its start with nothing, so it lands in "Everything
      // else"; picking it must not pull in every other leftover.
      final withLeftovers = [...all, cat('10', 'Another one')];
      expect(categoriesInChosenGroups(withLeftovers, {'9'}), isEmpty);
    });

    test('a huge group is cut at the limit', () {
      final big = [
        cat('0', 'Big'),
        for (var i = 1; i <= 60; i++) cat('$i', 'Big ➾ Part $i'),
      ];
      expect(categoriesInChosenGroups(big, {'0'}, max: 30), hasLength(30));
    });
  });

  group('the channels read for one line', () {
    const account = XtreamAccount(
      id: 'acc',
      name: 'Line',
      host: 'http://panel.invalid',
      username: 'u',
      liveCategoryIds: ['2'], // only "USA ➾ News" was ticked
    );

    ProviderContainer container(_Panel panel) {
      final c = ProviderContainer(
        overrides: [
          hiddenWordsProvider.overrideWith(_Words.new),
          xtreamClientProvider(account).overrideWith((ref) async => panel),
          xtreamChannelsProvider(account).overrideWith(
            (ref) async => [
              const XtreamChannel(
                streamId: '2-0',
                name: 'US: Ticked News',
                categoryId: '2',
              ),
            ],
          ),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    Future<List<String>> names(ProviderContainer c) async {
      c.listen(whatsOnScopeChannelsProvider(account), (_, _) {});
      return [
        for (final ch in await c.read(
          whatsOnScopeChannelsProvider(account).future,
        ))
          ch.name,
      ];
    }

    test('finds a channel filed under a neighbouring USA category', () async {
      final panel = _Panel(all, {
        '1': ['US: Plain USA'],
        '3': ['US: Comedy Central'],
        '4': ['US: Sports One', 'US: Hiddenword Shop'],
        '6': ['CA: Should not be fetched'],
        '8': ['DE: Should not be fetched'],
      });
      final found = await names(container(panel));
      expect(found, contains('US: Comedy Central'));
      expect(found.first, 'US: Ticked News'); // what was chosen comes first
      // Control: another group's categories were never asked for.
      expect(panel.asked, unorderedEquals(['1', '3', '4']));
      expect(found, isNot(contains('CA: Should not be fetched')));
      // The person's hidden words apply to what is read beyond their picks.
      expect(found, isNot(contains('US: Hiddenword Shop')));
    });

    test(
      'a neighbour that fails costs its own channels, not the answer',
      () async {
        final panel = _Panel(all, {
          '3': ['US: Comedy Central'],
        })..failing = {'1'};
        final found = await names(container(panel));
        expect(found, containsAll(['US: Ticked News', 'US: Comedy Central']));
      },
    );

    test(
      'a panel that will not list categories still answers from the chosen',
      () async {
        final panel = _Panel(all, const {})..categoriesDown = true;
        expect(await names(container(panel)), ['US: Ticked News']);
      },
    );
  });
}

class _Panel extends XtreamClient {
  _Panel(this.categories, this.lineUp)
    : super(host: 'http://panel.invalid', username: 'u', password: 'p');

  final List<XtreamCategory> categories;
  final Map<String, List<String>> lineUp;
  final asked = <String>[];
  Set<String> failing = {};
  bool categoriesDown = false;

  @override
  Future<List<XtreamCategory>> liveCategories() async {
    if (categoriesDown) throw Exception('down');
    return categories;
  }

  @override
  Future<List<XtreamChannel>> liveStreams(String categoryId) async {
    asked.add(categoryId);
    if (failing.contains(categoryId)) throw Exception('bad category');
    return [
      for (final (i, n) in (lineUp[categoryId] ?? const <String>[]).indexed)
        XtreamChannel(
          streamId: '$categoryId-$i',
          name: n,
          categoryId: categoryId,
        ),
    ];
  }
}

class _Words extends HiddenWordsController {
  @override
  List<String> build() => const ['hiddenword'];
}
