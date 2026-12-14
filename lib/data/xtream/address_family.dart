import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';

/// A copy of [options]' client that connects over one address family only.
///
/// Dart connects over IPv4 to a dual-stack name even when the system lists the
/// IPv6 address first, unlike libmpv and most other players. A panel measured
/// 2026-12-13 refused every IPv4 request with 403, with or without a login,
/// and answered over IPv6 (PHASE0_FINDINGS.md, Q9).
Dio dioOverFamily(InternetAddressType family, BaseOptions options) {
  return Dio(options)
    ..httpClientAdapter = IOHttpClientAdapter(
      createHttpClient: () => HttpClient()
        ..connectionFactory = (uri, proxyHost, proxyPort) async {
          // Behind a proxy the family to the panel is the proxy's choice.
          if (proxyHost != null) {
            return Socket.startConnect(proxyHost, proxyPort!);
          }
          final found = await InternetAddress.lookup(uri.host, type: family);
          final task = await Socket.startConnect(found.first, uri.port);
          if (uri.scheme != 'https') return task;
          // Connected by address, so the name has to be given again for the
          // certificate to be checked against.
          return ConnectionTask.fromSocket(
            task.socket.then((s) => SecureSocket.secure(s, host: uri.host)),
            task.cancel,
          );
        },
    );
}
