import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jobseeker_alert/data/download/apk_transport.dart';

void main() {
  test('native adapter streams responses, disables auto redirects and carries no credentials', () async {
    // HTTP is used only to test the low-level adapter against loopback. The
    // service's redirect policy independently rejects every HTTP URL.
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final requests = <HttpRequest>[];
    server.listen((request) async {
      requests.add(request);
      if (request.uri.path == '/first') {
        request.response.statusCode = 302;
        request.response.headers.set('location', '/asset');
        request.response.headers.set('set-cookie', 'private=must-not-forward');
      } else {
        request.response.add([1, 2]);
        request.response.add([3]);
      }
      await request.response.close();
    });
    final cancellation = ApkCancellation();
    final transport = IoApkTransport().create(
      cancellation,
      const Duration(seconds: 2),
    );
    try {
      final base = Uri.parse('http://127.0.0.1:${server.port}');
      final redirect = await transport.open(base.resolve('/first'));
      expect(redirect.status, 302);
      expect(requests.length, 1);
      await redirect.discard();
      final result = await transport.open(base.resolve('/asset'));
      expect(await result.body.expand((chunk) => chunk).toList(), [1, 2, 3]);
      for (final request in requests) {
        expect(request.headers.value('authorization'), isNull);
        expect(request.headers.value('cookie'), isNull);
        expect(request.headers.value('accept-encoding'), 'identity');
      }
    } finally {
      transport.close();
      await server.close(force: true);
    }
  });
}
