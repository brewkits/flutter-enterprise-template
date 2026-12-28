import 'package:core_domain/constants/enum/api_code.dart';
import 'package:core_network_api/model/api_data_response.dart';
import 'package:core_network_api/model/api_error.dart';
import 'package:core_network_api/model/api_response.dart';
import 'package:core_network_api/model/network_response.dart';
import 'package:core_network_api/model/pagination.dart';
import 'package:core_network_api/model/paginated_response.dart';
import 'package:core_network_api/converter/int_or_string_converter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // ── ApiDataResponse ──────────────────────────────────────────────────────

  group('ApiDataResponse', () {
    test('stores data', () {
      final resp = ApiDataResponse({'key': 'value'});
      expect(resp.data, {'key': 'value'});
    });

    test('allows null data', () {
      final resp = ApiDataResponse(null);
      expect(resp.data, isNull);
    });
  });

  // ── ApiError ─────────────────────────────────────────────────────────────

  group('ApiError', () {
    test('fromJson parses code, message, and messageJa', () {
      final json = <String, dynamic>{
        'code': 'syst.404',
        'message': 'Not found',
        'message_ja': '見つかりません',
      };
      final error = ApiError.fromJson(json);
      expect(error.code, ApiCode.notFound);
      expect(error.message, 'Not found');
      expect(error.messageJa, '見つかりません');
    });

    test('fromJson handles null fields', () {
      final json = <String, dynamic>{
        'code': null,
        'message': null,
        'message_ja': null,
      };
      final error = ApiError.fromJson(json);
      expect(error.code, isNull);
      expect(error.message, isNull);
    });

    test('toJson round-trip preserves fields', () {
      final error = ApiError(
        code: ApiCode.badRequest,
        message: 'bad',
        messageJa: '悪い',
      );
      final json = error.toJson();
      expect(json['code'], 'syst.400');
      expect(json['message'], 'bad');
      expect(json['message_ja'], '悪い');
    });
  });

  // ── ApiResponse ──────────────────────────────────────────────────────────

  group('ApiResponse', () {
    test('fromJson with error and data', () {
      final json = <String, dynamic>{
        'error': {'code': 'syst.500', 'message': 'Internal'},
        'data': {'id': 1},
      };
      final resp = ApiResponse.fromJson(json);
      expect(resp.error, isNotNull);
      expect(resp.error!.code, ApiCode.internalError);
      expect(resp.data, {'id': 1});
    });

    test('fromJson with null json', () {
      final resp = ApiResponse.fromJson(null);
      expect(resp.error, isNull);
      expect(resp.data, isNull);
    });

    test('fromJson with non-map error field ignores it', () {
      final json = <String, dynamic>{
        'error': 'string_error',
        'data': null,
      };
      final resp = ApiResponse.fromJson(json);
      expect(resp.error, isNull);
    });

    test('toJson round-trip', () {
      final resp = ApiResponse(
        error: ApiError(message: 'test'),
        data: [1, 2, 3],
      );
      final json = resp.toJson();
      expect(json['data'], [1, 2, 3]);
      expect(json['error'], isA<Map<String, dynamic>>());
    });

    test('valid returns true when json has error key', () {
      expect(ApiResponse.valid({'error': null}), isTrue);
    });

    test('valid returns true when json has data key', () {
      expect(ApiResponse.valid({'data': []}), isTrue);
    });

    test('valid returns false for non-map', () {
      expect(ApiResponse.valid('string'), isFalse);
      expect(ApiResponse.valid(null), isFalse);
      expect(ApiResponse.valid(123), isFalse);
    });

    test('valid returns false for map without error/data keys', () {
      expect(ApiResponse.valid({'other': 'value'}), isFalse);
    });
  });

  // ── NetworkResponse ──────────────────────────────────────────────────────

  group('NetworkResponse', () {
    test('isSuccess for 200', () {
      const resp = NetworkResponse(data: 'ok', statusCode: 200);
      expect(resp.isSuccess, isTrue);
    });

    test('isSuccess for 201', () {
      const resp = NetworkResponse(data: null, statusCode: 201);
      expect(resp.isSuccess, isTrue);
    });

    test('isSuccess for 204', () {
      const resp = NetworkResponse(data: null, statusCode: 204);
      expect(resp.isSuccess, isTrue);
    });

    test('isSuccess is false for 4xx', () {
      const resp = NetworkResponse(data: null, statusCode: 400);
      expect(resp.isSuccess, isFalse);
    });

    test('isSuccess is false for 5xx', () {
      const resp = NetworkResponse(data: null, statusCode: 500);
      expect(resp.isSuccess, isFalse);
    });

    test('isSuccess is false when statusCode is null', () {
      const resp = NetworkResponse<dynamic>(data: null);
      expect(resp.isSuccess, isFalse);
    });

    test('stores data and statusMessage', () {
      const resp = NetworkResponse(
        data: {'body': true},
        statusCode: 200,
        statusMessage: 'OK',
      );
      expect(resp.data, {'body': true});
      expect(resp.statusMessage, 'OK');
    });
  });

  // ── Pagination ───────────────────────────────────────────────────────────

  group('Pagination', () {
    test('fromJson parses all fields', () {
      final json = <String, dynamic>{
        'page': 2,
        'items': 20,
        'total_pages': 10,
        'total_items': 200,
      };
      final p = Pagination.fromJson(json);
      expect(p.page, 2);
      expect(p.items, 20);
      expect(p.totalPages, 10);
      expect(p.totalItems, 200);
    });

    test('fromJson handles null fields', () {
      final p = Pagination.fromJson(<String, dynamic>{});
      expect(p.page, isNull);
      expect(p.items, isNull);
    });

    test('toJson round-trip', () {
      final p = Pagination(page: 1, items: 10, totalPages: 5, totalItems: 50);
      final json = p.toJson();
      expect(json['page'], 1);
      expect(json['total_pages'], 5);
    });
  });

  // ── PaginatedResponse ────────────────────────────────────────────────────

  group('PaginatedResponse', () {
    test('fromJson parses data list using generic factory', () {
      final json = <String, dynamic>{
        'data': [1, 2, 3],
        'pagination': {
          'page': 1,
          'items': 3,
          'total_pages': 1,
          'total_items': 3,
        },
      };
      final resp = PaginatedResponse<int>.fromJson(
        json,
        (obj) => obj! as int,
      );
      expect(resp.data, [1, 2, 3]);
      expect(resp.pagination?.page, 1);
    });

    test('toJson round-trip', () {
      final resp = PaginatedResponse<String>(
        data: ['a', 'b'],
        pagination: Pagination(page: 1, items: 2),
      );
      final json = resp.toJson((v) => v);
      expect(json['data'], ['a', 'b']);
      final paginationJson = json['pagination'];
      // Generated toJson converts Pagination to Map<String, dynamic>.
      expect(paginationJson, isNotNull);
      if (paginationJson is Map) {
        expect(paginationJson['page'], 1);
      } else {
        // If the generated code returns the Pagination object directly,
        // verify via the object itself.
        expect((paginationJson as Pagination).page, 1);
      }
    });

    test('default data is empty list', () {
      final resp = PaginatedResponse<int>();
      expect(resp.data, isEmpty);
      expect(resp.pagination, isNull);
    });
  });

  // ── IntOrStringConverter ─────────────────────────────────────────────────

  group('IntOrStringConverter', () {
    const converter = IntOrStringConverter();

    test('fromJson with int returns int', () {
      expect(converter.fromJson(42), 42);
    });

    test('fromJson with String returns parsed int', () {
      expect(converter.fromJson('123'), 123);
    });

    test('fromJson with invalid String returns null', () {
      expect(converter.fromJson('abc'), isNull);
    });

    test('fromJson with double returns truncated int', () {
      expect(converter.fromJson(3.14), 3);
    });

    test('fromJson with null returns null', () {
      expect(converter.fromJson(null), isNull);
    });

    test('toJson returns the int as-is', () {
      expect(converter.toJson(42), 42);
    });

    test('toJson with null returns null', () {
      expect(converter.toJson(null), isNull);
    });
  });
}
