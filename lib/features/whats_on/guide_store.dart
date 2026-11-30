import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

import '../../data/guide/xmltv_guide.dart';
import '../../data/whats_on/web_result.dart';
import '../../i18n/strings.g.dart';

const _kGuideUrls = 'whatson.guideUrls';

/// How long a downloaded guide is used before it is fetched again. A guide is
/// regenerated about hourly by the sources measured (2026-11-29), but a
/// lookup does not need the hour: six keeps the data usable and the downloads
/// few, which matters when one file is tens of megabytes.
const guideMaxAge = Duration(hours: 6);

/// The guide URLs the person added (§5, §21.6), in priority order.
///
/// **In secure storage, not the settings box.** A guide address can carry a
/// username and password (an Xtream panel serves `xmltv.php?username=...`), so
/// it is a secret like any other key (§3). It does travel in §17's transfer
/// bundle, as its own item the receiver can decline: the bundle already carries
/// IPTV logins and API keys, so a guide address is no more exposed there, and
/// retyping one on a TV is the cost of leaving it out. (Left out at first, with
/// the reason "it can hold a login"; reversed 2026-11-29 for that cost.)
///
/// The app ships no guide address and suggests none: the person brings their
/// own, which is what keeps the app from looking like it curates sources
/// (§8.3).
final guideUrlsProvider =
    AsyncNotifierProvider<GuideUrlsController, List<String>>(
      GuideUrlsController.new,
    );

/// How a guide is downloaded. Overridden in tests.
final guideDioProvider = Provider<Dio>(
  (ref) => Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      // A national guide is tens of megabytes; a slow link is normal.
      receiveTimeout: const Duration(minutes: 5),
      headers: const {'User-Agent': 'SubnextPlayer'},
    ),
  ),
);

class GuideUrlsController extends AsyncNotifier<List<String>> {
  static const _storage = FlutterSecureStorage();

  /// Each is a download and a scan; more than a few is a mistake.
  static const maxGuides = 4;

  @override
  Future<List<String>> build() async {
    final raw = await _storage.read(key: _kGuideUrls);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final d = jsonDecode(raw);
      return d is List
          ? [
              for (final u in d)
                if (u is String) u,
            ]
          : const [];
    } on FormatException {
      return const [];
    }
  }

  /// Checks [url] by reading the first bytes, and saves it only if they look
  /// like a guide, so a mistyped address or a web page shows here. Throws
  /// [WhatsOnException] with a message fit to show.
  Future<void> add(String url) async {
    final trimmed = url.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        !(uri.isScheme('http') || uri.isScheme('https')) ||
        uri.host.isEmpty) {
      throw WhatsOnException(tr.whatsOn.guide.errors.badAddress);
    }
    final current = state.value ?? const <String>[];
    if (current.contains(trimmed)) {
      throw WhatsOnException(tr.whatsOn.guide.errors.alreadyAdded);
    }
    if (current.length >= maxGuides) {
      throw WhatsOnException(tr.whatsOn.guide.errors.tooMany(n: maxGuides));
    }
    final head = <int>[];
    // Cancelled once the first bytes are in, so the rest of a tens-of-
    // megabytes file is not downloaded. (Draining the stream instead threw
    // "already listened to" after the loop, which nothing caught, and the
    // button stayed on "Checking" for good: seen on the first Windows run,
    // 2026-11-29.)
    final cancel = CancelToken();
    try {
      await () async {
        final r = await ref
            .read(guideDioProvider)
            .get<ResponseBody>(
              trimmed,
              cancelToken: cancel,
              options: Options(responseType: ResponseType.stream),
            );
        await for (final chunk in r.data!.stream) {
          head.addAll(chunk);
          if (head.length >= 512) break;
        }
      }().timeout(const Duration(seconds: 30));
      cancel.cancel('enough read');
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      throw WhatsOnException(
        status == null
            ? tr.whatsOn.guide.errors.unreachable
            : tr.whatsOn.guide.errors.status(status: status),
      );
    } on TimeoutException {
      cancel.cancel('too slow');
      throw WhatsOnException(tr.whatsOn.guide.errors.unreachable);
    }
    if (!looksLikeGuide(head)) {
      throw WhatsOnException(tr.whatsOn.guide.errors.notAGuide);
    }
    await _write([...current, trimmed]);
  }

  /// Stores addresses that arrived from another device (§17), without fetching
  /// them: they were checked where they were added. Added after the ones here,
  /// sender's order kept, no repeats, up to [maxGuides]; nothing already here
  /// is removed, since a TV may have a guide the phone has never seen.
  Future<void> restore(List<String> urls) async {
    final merged = [...await future];
    for (final u in urls) {
      if (merged.length >= maxGuides) break;
      if (!merged.contains(u)) merged.add(u);
    }
    await _write(merged);
  }

  Future<void> removeAt(int index) async {
    final current = [...?state.value];
    if (index < 0 || index >= current.length) return;
    final removed = current.removeAt(index);
    await _write(current);
    await _forget(removed);
  }

  Future<void> _write(List<String> next) async {
    await _storage.write(key: _kGuideUrls, value: jsonEncode(next));
    state = AsyncData(next);
  }
}

/// The downloaded guide files, fetching any that are missing or older than
/// [guideMaxAge]. A guide that cannot be fetched is skipped while another
/// works, and an older copy of it is used rather than none; it is an error
/// only when there is nothing to search.
///
/// Kept on disk in the app's own support folder, which is where guide data
/// belongs (§5): unlike a search engine's results there is no term against
/// storing it, and re-downloading tens of megabytes per lookup would be the
/// worse behaviour on a TV box.
final guideFilesProvider = FutureProvider.autoDispose<List<File>>((ref) async {
  final urls = ref.watch(guideUrlsProvider).value ?? const <String>[];
  if (urls.isEmpty) throw WhatsOnException(tr.whatsOn.errors.notSetUp);
  final dir = await _guideDir();
  final dio = ref.read(guideDioProvider);
  final files = <File>[];
  Object? firstError;
  for (final url in urls) {
    final file = _fileFor(dir, url);
    final fresh =
        file.existsSync() &&
        DateTime.now().difference(file.lastModifiedSync()) < guideMaxAge;
    if (!fresh) {
      try {
        final part = File('${file.path}.part');
        await dio.download(url, part.path);
        if (file.existsSync()) await file.delete();
        await part.rename(file.path);
      } catch (e) {
        firstError ??= e;
      }
    }
    if (file.existsSync()) files.add(file);
  }
  if (files.isEmpty) {
    throw WhatsOnException(
      firstError is DioException && firstError.response?.statusCode != null
          ? tr.whatsOn.guide.errors.status(
              status: firstError.response!.statusCode!,
            )
          : tr.whatsOn.guide.errors.unreachable,
    );
  }
  return files;
});

/// The guide files that are already on the device for [urls], whatever their
/// age, in the order given. Never touches the network: Live TV's "what is on"
/// line uses what a What's on search has fetched and fetches nothing itself.
Future<List<File>> cachedGuideFiles(List<String> urls) async {
  final dir = await _guideDir();
  return [
    for (final url in urls)
      if (_fileFor(dir, url).existsSync()) _fileFor(dir, url),
  ];
}

Future<Directory> _guideDir() async {
  final base = await getApplicationSupportDirectory();
  final dir = Directory('${base.path}${Platform.pathSeparator}guides');
  if (!dir.existsSync()) await dir.create(recursive: true);
  return dir;
}

/// A stable file name per address that does not put the address, which may
/// hold credentials, in the file system.
File _fileFor(Directory dir, String url) {
  var h = 0xcbf29ce484222325; // FNV-1a, 64 bit
  for (final c in utf8.encode(url)) {
    h = ((h ^ c) * 0x100000001b3) & 0x7fffffffffffffff;
  }
  return File(
    '${dir.path}${Platform.pathSeparator}${h.toRadixString(16)}.guide',
  );
}

/// Deletes the downloaded copy of a removed guide.
Future<void> _forget(String url) async {
  try {
    final f = _fileFor(await _guideDir(), url);
    if (f.existsSync()) await f.delete();
  } catch (_) {}
}
