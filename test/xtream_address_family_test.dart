// Q9 (PHASE0_FINDINGS.md): a panel can refuse one address family outright.
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:relay_player/data/xtream/xtream_client.dart';

class _Answers implements HttpClientAdapter {
  _Answers(this.status, this.body);

  final int status;
  final String body;
  int asked = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    asked++;
    return ResponseBody.fromString(
      body,
      status,
      headers: {
        Headers.contentTypeHeader: [
          body.startsWith('{') ? 'application/json' : 'text/html',
        ],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Dio _dio(_Answers answers) =>
    Dio(BaseOptions(validateStatus: (c) => c != null && c < 500))
      ..httpClientAdapter = answers;

const _ok = '{"user_info":{"auth":1,"status":"Active"}}';
const _refused = '<html>403 Forbidden</html>';

void main() {
  // The remembered family is per host, so each test uses its own.
  XtreamClient client(
    String host, {
    required _Answers usual,
    required _Answers v6,
    required _Answers v4,
  }) => XtreamClient(
    host: host,
    username: 'user',
    password: 'pw',
    dio: _dio(usual),
    dioOver: (f) => _dio(f == InternetAddressType.IPv6 ? v6 : v4),
  );

  test('a refusal is retried over IPv6, and that is remembered', () async {
    final usual = _Answers(403, _refused);
    final v6 = _Answers(200, _ok);
    final v4 = _Answers(403, _refused);
    XtreamClient make() =>
        client('http://a.example', usual: usual, v6: v6, v4: v4);

    expect((await make().authenticate()).isActive, isTrue);
    expect((await make().authenticate()).isActive, isTrue);
    expect(usual.asked, 1);
    expect(v6.asked, 2);
    expect(v4.asked, 0);
  });

  test('a panel that answers is asked once', () async {
    final usual = _Answers(200, _ok);
    final v6 = _Answers(200, _ok);
    final v4 = _Answers(200, _ok);

    await client('http://b.example', usual: usual, v6: v6, v4: v4)
        .authenticate();

    expect((usual.asked, v6.asked, v4.asked), (1, 0, 0));
  });

  test('refused both ways is still reported', () async {
    final no = _Answers(403, _refused);

    await expectLater(
      client('http://c.example', usual: no, v6: no, v4: no).authenticate(),
      throwsA(isA<XtreamException>()),
    );
    expect(no.asked, 3);
  });
}
