import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:relay_player/data/ai/ai_provider.dart';
import 'package:relay_player/data/ai/model_list.dart';
import 'package:relay_player/data/local/app_settings_store.dart';
import 'package:relay_player/features/ai/ai_controller.dart';
import 'package:relay_player/features/settings/settings_controller.dart';

/// The AI providers as one list, in the order they are tried (Settings, AI
/// features), and the model choices offered when adding one.
void main() {
  group('model list', () {
    test('ids are read from the OpenAI-style response, sorted', () {
      expect(
        parseModelIds({
          'data': [
            {'id': 'b-model'},
            {'id': 'a-model'},
            {'object': 'no id'},
            'junk',
          ],
        }),
        ['a-model', 'b-model'],
      );
      expect(parseModelIds(null), isEmpty);
      expect(parseModelIds({'data': 'nope'}), isEmpty);
    });

    test('free models come first when prices are listed, and paid ones stay',
        () {
      final ids = parseModelIds({
        'data': [
          {
            'id': 'vendor/paid',
            'pricing': {'prompt': '0.000001', 'completion': '0.000002'},
          },
          {
            'id': 'vendor/free-by-price',
            'pricing': {'prompt': '0', 'completion': '0'},
          },
          {'id': 'vendor/tagged:free'},
          {
            // Free to send but not to answer: not free.
            'id': 'vendor/half',
            'pricing': {'prompt': '0', 'completion': '0.000002'},
          },
        ],
      }, freeFirst: true);
      expect(ids.take(2), ['vendor/free-by-price', 'vendor/tagged:free']);
      expect(ids, containsAll(['vendor/paid', 'vendor/half']));
      // Control: without the flag nothing is moved ahead.
      expect(
        parseModelIds({
          'data': [
            {'id': 'z/free:free'},
            {'id': 'a/paid'},
          ],
        }),
        ['a/paid', 'z/free:free'],
      );
    });

    test('presets that have a default name a model, and the first needs none',
        () {
      expect(AiPreset.values.first, AiPreset.nvidia);
      expect(AiPreset.nvidia.model, startsWith('nvidia/nemotron'));
      expect(AiPreset.openRouter.model, 'openrouter/free');
      // Nothing was run against these, so no default is claimed.
      expect(AiPreset.gemini.model, isEmpty);
      expect(AiPreset.custom.model, isEmpty);
      expect(AiPreset.openRouter.listsPrices, isTrue);
      expect(AiPreset.nvidia.listsPrices, isFalse);
    });
  });

  group('removing providers from the list', () {
    late Directory dir;
    late AppSettingsStore store;

    const first = AiProviderConfig(
      preset: AiPreset.nvidia,
      baseUrl: 'https://one.example/v1',
      model: 'm1',
    );
    const second = AiProviderConfig(
      preset: AiPreset.openRouter,
      baseUrl: 'https://two.example/v1',
      model: 'm2',
    );
    const third = AiProviderConfig(
      preset: AiPreset.openAi,
      baseUrl: 'https://three.example/v1',
      model: 'm3',
    );

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('ai_list_test');
      Hive.init(dir.path);
      store = AppSettingsStore.withBox(await Hive.openBox<dynamic>('t'));
      FlutterSecureStorage.setMockInitialValues({
        'ai.key': 'k1',
        'ai.backupKey.0': 'k2',
        'ai.backupKey.1': 'k3',
      });
      await store.setStringMap('ai.provider', first.toJson());
      await store.setString(
        'ai.backups',
        jsonEncode([second.toJson(), third.toJson()]),
      );
      final granted = DateTime(2026, 11, 29).toIso8601String();
      await store.setStringMap('ai.consent', {
        'whatsOn|one.example': granted,
        'whatsOn|two.example': granted,
        'whatsOn|three.example': granted,
      });
    });

    tearDown(() async {
      await Hive.close();
      await dir.delete(recursive: true);
    });

    Future<ProviderContainer> app() async {
      final c = ProviderContainer(
        overrides: [appSettingsStoreProvider.overrideWithValue(store)],
      );
      addTearDown(c.dispose);
      await c.read(aiSetupProvider.future);
      await c.read(aiBackupsProvider.future);
      return c;
    }

    List<String> models(ProviderContainer c) => [
      for (final s in c.read(aiChainProvider)) s.config.model,
    ];

    test('the list is the main provider then the rest, in order', () async {
      final c = await app();
      expect(models(c), ['m1', 'm2', 'm3']);
    });

    test('removing a later one leaves the others, and forgets its consent',
        () async {
      final c = await app();
      await c.read(aiBackupsProvider.notifier).removeProvider(1);
      expect(models(c), ['m1', 'm3']);
      final consent = c.read(aiConsentProvider);
      expect(consent.keys, isNot(contains('whatsOn|two.example')));
      // Control: the others keep theirs.
      expect(consent.keys, contains('whatsOn|one.example'));
      expect(consent.keys, contains('whatsOn|three.example'));
    });

    test('removing the main one promotes the next, with its key', () async {
      final c = await app();
      await c.read(aiBackupsProvider.notifier).removeProvider(0);
      expect(models(c), ['m2', 'm3']);
      expect(c.read(aiSetupProvider).value!.apiKey, 'k2');
      expect(c.read(aiConsentProvider).keys, isNot(contains('whatsOn|one.example')));
      // Stored, not only in memory: a fresh read sees the same list.
      final again = ProviderContainer(
        overrides: [appSettingsStoreProvider.overrideWithValue(store)],
      );
      addTearDown(again.dispose);
      await again.read(aiSetupProvider.future);
      await again.read(aiBackupsProvider.future);
      expect([for (final s in again.read(aiChainProvider)) s.config.model], [
        'm2',
        'm3',
      ]);
    });

    test('removing the only provider leaves none, and no consent', () async {
      final c = await app();
      final n = c.read(aiBackupsProvider.notifier);
      await n.removeProvider(2);
      await n.removeProvider(1);
      expect(models(c), ['m1']);
      await n.removeProvider(0);
      expect(models(c), isEmpty);
      expect(c.read(aiConsentProvider), isEmpty);
    });
  });
}
