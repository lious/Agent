import 'dart:io';

import 'package:studio_model_install/studio_model_install.dart';
import 'package:test/test.dart';

const _token = 'hf_UNIT_TEST_SECRET_TOKEN_DO_NOT_LEAK_9f3a';
const _payload = [7, 17, 27, 37, 47, 57, 67, 77];

void _assertNoTokenLeak(Object? value) {
  final text = value.toString();
  expect(text, isNot(contains(_token)));
  if (value is File && value.existsSync()) {
    expect(value.readAsStringSync(), isNot(contains(_token)));
  }
}

Future<HttpServer> _bind() => HttpServer.bind(InternetAddress.loopbackIPv4, 0);

void main() {
  late Directory tmp;
  setUp(() {
    tmp = Directory.systemTemp.createTempSync('studio-gated-');
  });
  tearDown(() {
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  test('V-017 gated descriptor is unpinned and points at the official card', () {
    final repo = officialV017StableAudioOpenSmallRepo;
    expect(repo.repoId, 'stabilityai/stable-audio-open-small');
    expect(
      repo.cardUrl.toString(),
      'https://huggingface.co/stabilityai/stable-audio-open-small',
    );
    expect(repo.gated, isTrue);
    expect(repo.licenseAcceptanceRequired, isTrue);
    expect(repo.authScheme, 'bearer');
    expect(repo.pinnedDigestsReady, isFalse);
    expect(repo.officialPinReady, isFalse);
    expect(repo.validationTaskId, 'V-017');
    expect(repo.licenseStatus, 'unknown');
    expect(repo.licenseDisposition, 'allow_with_warning');
    expect(repo.grantRef, isNull);
    expect(officialStudioPackPins.containsKey(repo.repoId), isFalse);
    expect(
      officialStudioPackPins.keys.any(
        (id) => id.toLowerCase().contains('stable-audio'),
      ),
      isFalse,
    );
    expect(repo.sourceRevisionNote, contains('GatedRepo'));
    expect(repo.sourceRevisionNote, contains('No unofficial mirror is used'));
  });

  test('missing or blank token fails closed with zero HTTP requests', () async {
    var requests = 0;
    final server = await _bind();
    addTearDown(server.close);
    server.listen((request) async {
      requests++;
      request.response.statusCode = HttpStatus.ok;
      await request.response.close();
    });
    final dest = File('${tmp.path}/missing.bin');
    for (final provider in <HfTokenProvider>[
      () => null,
      () => '',
      () => '   ',
    ]) {
      requests = 0;
      final channel = GatedDownloadAuthChannel(
        tokenProvider: provider,
        allowedHosts: {'127.0.0.1'},
        allowInsecureLoopback: true,
      );
      addTearDown(channel.close);
      try {
        await channel.download(
          url: Uri.parse('http://127.0.0.1:${server.port}/model'),
          destination: dest,
          repo: officialV017StableAudioOpenSmallRepo,
        );
        fail('expected GATED_TOKEN_REQUIRED');
      } on GatedDownloadException catch (error) {
        expect(error.code, GatedDownloadErrorCode.tokenRequired);
        expect(error.code, gatedTokenRequired);
        expect(error.httpRequestCount, 0);
        expect(
          error.cardUrl.toString(),
          officialV017StableAudioOpenSmallRepo.cardUrl.toString(),
        );
        _assertNoTokenLeak(error);
      }
      expect(requests, 0);
      expect(dest.existsSync(), isFalse);
    }
  });

  test('non-HTTPS or non-allowlisted host refuses Bearer and makes no request',
      () async {
    var requests = 0;
    final server = await _bind();
    addTearDown(server.close);
    server.listen((request) async {
      requests++;
      request.response.statusCode = HttpStatus.ok;
      await request.response.close();
    });

    Future<void> expectDisallowed(Uri url, {Set<String>? hosts}) async {
      requests = 0;
      final channel = GatedDownloadAuthChannel(
        tokenProvider: () => _token,
        allowedHosts: hosts ?? GatedDownloadAuthChannel.defaultAllowedHosts,
        allowInsecureLoopback: false,
      );
      addTearDown(channel.close);
      try {
        await channel.download(
          url: url,
          destination: File('${tmp.path}/denied.bin'),
          repo: officialV017StableAudioOpenSmallRepo,
        );
        fail('expected GATED_AUTH_HOST_DISALLOWED for $url');
      } on GatedDownloadException catch (error) {
        expect(error.code, GatedDownloadErrorCode.authHostDisallowed);
        expect(error.httpRequestCount, 0);
        _assertNoTokenLeak(error);
        expect(error.toString(), isNot(contains(_token)));
      }
      expect(requests, 0);
    }

    await expectDisallowed(Uri.parse('http://huggingface.co/model'));
    await expectDisallowed(
      Uri.parse('https://example.com/model'),
    );
    await expectDisallowed(
      Uri.parse('http://127.0.0.1:${server.port}/model'),
      hosts: {'127.0.0.1'},
    );
  });

  test('HTTP 401 maps to GATED_AUTH_UNAUTHORIZED with cardUrl and redaction',
      () async {
    final server = await _bind();
    addTearDown(server.close);
    String? authorization;
    server.listen((request) async {
      authorization = request.headers.value(HttpHeaders.authorizationHeader);
      request.response.statusCode = HttpStatus.unauthorized;
      request.response.headers.set('x-error-code', 'GatedRepo');
      request.response.write('access restricted');
      await request.response.close();
    });
    final channel = GatedDownloadAuthChannel(
      tokenProvider: () => _token,
      allowedHosts: {'127.0.0.1'},
      allowInsecureLoopback: true,
    );
    addTearDown(channel.close);
    try {
      await channel.download(
        url: Uri.parse('http://127.0.0.1:${server.port}/LICENSE'),
        destination: File('${tmp.path}/license.txt'),
        repo: officialV017StableAudioOpenSmallRepo,
      );
      fail('expected GATED_AUTH_UNAUTHORIZED');
    } on GatedDownloadException catch (error) {
      expect(error.code, GatedDownloadErrorCode.authUnauthorized);
      expect(error.statusCode, 401);
      expect(error.xErrorCode, 'GatedRepo');
      expect(
        error.cardUrl.toString(),
        'https://huggingface.co/stabilityai/stable-audio-open-small',
      );
      expect(error.httpRequestCount, 1);
      _assertNoTokenLeak(error);
      expect(error.toString(), contains('card='));
    }
    expect(authorization, 'Bearer $_token');
  });

  test('HTTP 403 maps to GATED_LICENSE_NOT_ACCEPTED with cardUrl and redaction',
      () async {
    final server = await _bind();
    addTearDown(server.close);
    server.listen((request) async {
      request.response.statusCode = HttpStatus.forbidden;
      request.response.write('license not accepted');
      await request.response.close();
    });
    final channel = GatedDownloadAuthChannel(
      tokenProvider: () => _token,
      allowedHosts: {'127.0.0.1'},
      allowInsecureLoopback: true,
    );
    addTearDown(channel.close);
    try {
      await channel.download(
        url: Uri.parse('http://127.0.0.1:${server.port}/model.safetensors'),
        destination: File('${tmp.path}/model.safetensors'),
        repo: officialV017StableAudioOpenSmallRepo,
      );
      fail('expected GATED_LICENSE_NOT_ACCEPTED');
    } on GatedDownloadException catch (error) {
      expect(error.code, GatedDownloadErrorCode.licenseNotAccepted);
      expect(error.statusCode, 403);
      expect(
        error.cardUrl.toString(),
        'https://huggingface.co/stabilityai/stable-audio-open-small',
      );
      _assertNoTokenLeak(error);
    }
  });

  test(
    'cross-host redirect attaches Bearer on hop 1 and strips it on hop 2',
    () async {
      final hop2 = await _bind();
      addTearDown(hop2.close);
      String? hop2Authorization;
      hop2.listen((request) async {
        hop2Authorization = request.headers.value(
          HttpHeaders.authorizationHeader,
        );
        request.response.statusCode = HttpStatus.ok;
        request.response.add(_payload);
        await request.response.close();
      });

      final hop1 = await _bind();
      addTearDown(hop1.close);
      String? hop1Authorization;
      hop1.listen((request) async {
        hop1Authorization = request.headers.value(
          HttpHeaders.authorizationHeader,
        );
        request.response.statusCode = HttpStatus.found;
        request.response.headers.set(
          HttpHeaders.locationHeader,
          'http://localhost:${hop2.port}/cdn/model.bin',
        );
        await request.response.close();
      });

      final dest = File('${tmp.path}/model.bin');
      final channel = GatedDownloadAuthChannel(
        tokenProvider: () => _token,
        allowedHosts: {'127.0.0.1'},
        allowInsecureLoopback: true,
      );
      addTearDown(channel.close);
      final expected = sha256Hex(_payload);
      final result = await channel.download(
        url: Uri.parse('http://127.0.0.1:${hop1.port}/resolve/main/model.bin'),
        destination: dest,
        expectedSha256: expected,
        repo: officialV017StableAudioOpenSmallRepo,
      );
      expect(hop1Authorization, 'Bearer $_token');
      expect(hop2Authorization, isNull);
      expect(result.hops, hasLength(2));
      expect(result.hops[0].authorizationAttached, isTrue);
      expect(result.hops[1].authorizationAttached, isFalse);
      expect(result.hops[1].url.host, 'localhost');
      expect(result.digestSha256, expected);
      expect(dest.readAsBytesSync(), _payload);
      expect(result.bytesWritten, _payload.length);
      expect(result.httpRequestCount, 2);
      expect(result.licenseStatus, 'unknown');
      expect(result.licenseDisposition, 'allow_with_warning');
      expect(result.grantRef, isNull);
      _assertNoTokenLeak(result);
      _assertNoTokenLeak(dest);
      _assertNoTokenLeak(result.hops);
      expect(File('${dest.path}.part').existsSync(), isFalse);
    },
  );

  test('SHA-256 mismatch fails closed and deletes the partial file', () async {
    final server = await _bind();
    addTearDown(server.close);
    server.listen((request) async {
      request.response.statusCode = HttpStatus.ok;
      request.response.add(_payload);
      await request.response.close();
    });
    final dest = File('${tmp.path}/bad.bin');
    final channel = GatedDownloadAuthChannel(
      tokenProvider: () => _token,
      allowedHosts: {'127.0.0.1'},
      allowInsecureLoopback: true,
    );
    addTearDown(channel.close);
    try {
      await channel.download(
        url: Uri.parse('http://127.0.0.1:${server.port}/model.bin'),
        destination: dest,
        expectedSha256:
            '0000000000000000000000000000000000000000000000000000000000000000',
        repo: officialV017StableAudioOpenSmallRepo,
      );
      fail('expected digest mismatch');
    } on GatedDownloadException catch (error) {
      expect(error.code, modelPackBadSignature);
      expect(error.path, 'digest');
      _assertNoTokenLeak(error);
    }
    expect(dest.existsSync(), isFalse);
    expect(File('${dest.path}.part').existsSync(), isFalse);
  });

  test('redactToken never leaves the raw secret in diagnostics', () {
    expect(redactToken('Authorization: Bearer $_token', _token), 'Authorization: Bearer ***');
    expect(redactToken('empty', null), 'empty');
    expect(redactToken('blank', '  '), 'blank');
  });

  test('default allowlist is huggingface.co and does not mint a commercial grant',
      () {
    expect(
      GatedDownloadAuthChannel.defaultAllowedHosts,
      {'huggingface.co'},
    );
    final channel = GatedDownloadAuthChannel(tokenProvider: () => _token);
    addTearDown(channel.close);
    expect(
      channel.mayAttachAuthorization(
        Uri.parse(
          'https://huggingface.co/stabilityai/stable-audio-open-small',
        ),
      ),
      isTrue,
    );
    expect(
      channel.mayAttachAuthorization(
        Uri.parse('https://cas-bridge.xethub.hf.co/object'),
      ),
      isFalse,
    );
    expect(officialV017StableAudioOpenSmallRepo.grantRef, isNull);
  });
}
