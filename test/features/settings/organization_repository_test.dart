import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jolinx_app/core/config/app_config.dart';
import 'package:jolinx_app/core/network/app_exception.dart';
import 'package:jolinx_app/core/network/api_client.dart';
import 'package:jolinx_app/core/storage/offline_cache_dao.dart';
import 'package:jolinx_app/features/settings/data/organization_repository.dart';
import '../../support/fakes.dart';

class _MemoryOfflineCacheDao implements OfflineCacheDao {
  final Map<String, Map<String, dynamic>> store = {};

  @override
  Future<void> save(String key, Map<String, dynamic> data) async {
    store[key] = Map<String, dynamic>.from(data);
  }

  @override
  Future<Map<String, dynamic>?> load(String key) async {
    final val = store[key];
    return val == null ? null : Map<String, dynamic>.from(val);
  }

  @override
  Future<DateTime?> getLastUpdated(String key) async => null;

  @override
  Future<void> clear(String key) async {
    store.remove(key);
  }

  @override
  Future<void> clearForTenant(String tenantId) async {
    store.clear();
  }

  @override
  Future<void> clearAll() async {
    store.clear();
  }

  @override
  Future<void> clearLegacyUnscoped() async {}
}

ApiClient clientWith(ScriptedAdapter adapter) => ApiClient(
      config: AppConfig.forTest(
        apiBaseUrl: Uri.parse('https://api.test.local'),
        environment: AppEnvironment.dev,
      ),
      tokenStore: InMemoryTokenStore(),
      refresher: (_) async => TokenPair(
        accessToken: 'a',
        refreshToken: 'r',
        expiresAt: DateTime.now().toUtc().add(const Duration(minutes: 15)),
      ),
      dio: Dio(BaseOptions(baseUrl: 'https://api.test.local'))
        ..httpClientAdapter = adapter,
    );

void main() {
  group('OrganizationRepository HTTP contract', () {
    test('get parses organization fields', () async {
      final adapter = ScriptedAdapter([
        ScriptedResponse(
            200,
            jsonEncode({
              'name': 'JolinX Ltd',
              'address': '123 Main St, Dar es Salaam',
              'phone': '+255700000000',
              'email': 'info@jolinx.co.tz',
              'taxId': 'TZ-123456',
              'countryCode': 'TZ',
              'currency': 'TZS',
            })),
      ]);
      final repository = OrganizationRepository(apiClient: clientWith(adapter));

      final org = await repository.get();

      expect(adapter.requests.single.path, contains('/api/v1/organization'));
      expect(org.name, 'JolinX Ltd');
      expect(org.address, '123 Main St, Dar es Salaam');
      expect(org.phone, '+255700000000');
      expect(org.email, 'info@jolinx.co.tz');
      expect(org.taxId, 'TZ-123456');
      expect(org.countryCode, 'TZ');
      expect(org.currency, 'TZS');
    });

    test('get returns null fields when absent from response', () async {
      final adapter = ScriptedAdapter([
        ScriptedResponse(200, jsonEncode(<String, dynamic>{})),
      ]);
      final repository = OrganizationRepository(apiClient: clientWith(adapter));

      final org = await repository.get();

      expect(org.name, isNull);
      expect(org.email, isNull);
      expect(org.currency, isNull);
    });

    test('update sends correct body with PUT', () async {
      final adapter = ScriptedAdapter([
        ScriptedResponse(
            200,
            jsonEncode({
              'name': 'Updated Name',
              'address': 'New Address',
            })),
      ]);
      final repository = OrganizationRepository(apiClient: clientWith(adapter));

      final org = await repository.update({
        'name': 'Updated Name',
        'address': 'New Address',
      });

      expect(adapter.requests.single.method, 'PUT');
      expect(adapter.requests.single.path, contains('/api/v1/organization'));
      final body =
          jsonDecode(adapter.requests.single.body!) as Map<String, dynamic>;
      expect(body['name'], 'Updated Name');
      expect(body['address'], 'New Address');
      expect(org.name, 'Updated Name');
    });

    test('get throws ServerException on 500', () async {
      final adapter = ScriptedAdapter([
        ScriptedResponse(
            500,
            jsonEncode({
              'title': 'Server',
              'detail': 'Something broke.',
              'code': 'Server',
            })),
      ]);
      final repository = OrganizationRepository(apiClient: clientWith(adapter));

      await expectLater(
        repository.get(),
        throwsA(isA<ServerException>()),
      );
    });

    test('update throws ServerException on 500', () async {
      final adapter = ScriptedAdapter([
        ScriptedResponse(
            500,
            jsonEncode({
              'title': 'Server',
              'detail': 'Something broke.',
              'code': 'Server',
            })),
      ]);
      final repository = OrganizationRepository(apiClient: clientWith(adapter));

      await expectLater(
        repository.update({'name': 'X'}),
        throwsA(isA<ServerException>()),
      );
    });

    test(
        'stamp upload, replace, and permanent wipe via R2 storage endpoints & device cache',
        () async {
      final cache = _MemoryOfflineCacheDao();
      final adapter = ScriptedAdapter([
        // 1. PUT /organization (no signatureBase64 sent to DB)
        ScriptedResponse(200, jsonEncode({'name': 'Acme Ltd'})),
        // 2. POST /organization/stamp (upload V1 to Cloudflare R2)
        ScriptedResponse(
            200,
            jsonEncode({
              'name': 'Acme Ltd',
              'stampKey': 'tenants/1/stamps/v1.png',
              'stampUrl': 'https://cdn.test/tenants/1/stamps/v1.png',
            })),
        // 3. PUT /organization
        ScriptedResponse(
            200,
            jsonEncode({
              'name': 'Acme Ltd',
              'stampKey': 'tenants/1/stamps/v1.png',
            })),
        // 4. POST /organization/stamp (replace with V2)
        ScriptedResponse(
            200,
            jsonEncode({
              'name': 'Acme Ltd',
              'stampKey': 'tenants/1/stamps/v2.png',
              'stampUrl': 'https://cdn.test/tenants/1/stamps/v2.png',
            })),
        // 5. PUT /organization
        ScriptedResponse(
            200,
            jsonEncode({
              'name': 'Acme Ltd',
              'stampKey': 'tenants/1/stamps/v2.png',
            })),
        // 6. DELETE /organization/stamp (wipe from R2 + DB key)
        ScriptedResponse(
            200,
            jsonEncode({
              'name': 'Acme Ltd',
              'stampKey': null,
              'stampUrl': null,
            })),
      ]);
      final repository = OrganizationRepository(
        apiClient: clientWith(adapter),
        cache: cache,
      );

      final uploaded = await repository.update({
        'name': 'Acme Ltd',
        'signatureBase64': 'STAMP_V1',
      });
      final putBody0 =
          jsonDecode(adapter.requests[0].body!) as Map<String, dynamic>;
      expect(putBody0.containsKey('signatureBase64'), isFalse);
      expect(adapter.requests[1].method, 'POST');
      expect(adapter.requests[1].path, contains('/api/v1/organization/stamp'));
      expect(uploaded.stampKey, 'tenants/1/stamps/v1.png');
      expect(uploaded.signatureBase64, 'STAMP_V1');
      expect((await cache.load('organization_profile'))?['signatureBase64'],
          'STAMP_V1');

      final replaced = await repository.update({
        'signatureBase64': 'STAMP_V2',
      });
      expect(adapter.requests[3].method, 'POST');
      expect(replaced.stampKey, 'tenants/1/stamps/v2.png');
      expect(replaced.signatureBase64, 'STAMP_V2');

      final wiped = await repository.wipeSignatureStamp();
      expect(adapter.requests[5].method, 'DELETE');
      expect(adapter.requests[5].path, contains('/api/v1/organization/stamp'));
      expect(wiped.stampKey, isNull);
      expect(wiped.stampUrl, isNull);
      expect(wiped.signatureBase64, isNull);
      expect(wiped.hasSignature, isFalse);
      expect((await cache.load('organization_profile'))?['signatureBase64'],
          isNull);
    });

    test('get() wipes stale cached stamp when deleted on another device',
        () async {
      final cache = _MemoryOfflineCacheDao();
      await cache.save('organization_profile', {
        'name': 'Acme Ltd',
        'stampKey': 'tenants/1/stamps/old.png',
        'signatureBase64': 'OLD_STALE_STAMP',
      });

      final adapter = ScriptedAdapter([
        ScriptedResponse(
            200,
            jsonEncode({
              'name': 'Acme Ltd',
              'stampKey': null,
              'stampUrl': null,
            })),
      ]);
      final repository = OrganizationRepository(
        apiClient: clientWith(adapter),
        cache: cache,
      );

      final org = await repository.get();
      expect(org.stampKey, isNull);
      expect(org.signatureBase64, isNull);
      expect(org.hasSignature, isFalse);
      expect((await cache.load('organization_profile'))?['signatureBase64'],
          isNull);
    });

    test('get() downloads updated stamp bytes when stampKey changes on server',
        () async {
      final cache = _MemoryOfflineCacheDao();
      await cache.save('organization_profile', {
        'name': 'Acme Ltd',
        'stampKey': 'tenants/1/stamps/v1.png',
        'signatureBase64': 'OLD_V1',
      });

      final adapter = ScriptedAdapter([
        ScriptedResponse(
            200,
            jsonEncode({
              'name': 'Acme Ltd',
              'stampKey': 'tenants/1/stamps/v2.png',
            })),
        const ScriptedResponse(200, 'NEW_PNG_BYTES'),
      ]);
      final repository = OrganizationRepository(
        apiClient: clientWith(adapter),
        cache: cache,
      );

      final org = await repository.get();
      expect(org.stampKey, 'tenants/1/stamps/v2.png');
      expect(org.signatureBase64, base64Encode(utf8.encode('NEW_PNG_BYTES')));
      expect(adapter.requests[1].path, contains('/api/v1/organization/stamp'));
    });
  });
}
