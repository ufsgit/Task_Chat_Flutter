import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:task_chat/api/api.dart';
import 'package:task_chat/api/cloudflare_r2_service.dart';
import 'package:task_chat/api/document_upload_service.dart';
import 'package:task_chat/login_page/token_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    TokenStorage.useMemoryOnly = true;
  });

  tearDown(() {
    TokenStorage.useMemoryOnly = false;
  });

  group('DocumentUploadService Unit Tests', () {
    test('uploadFile successfully uploads bytes and returns server URL', () async {
      final mockClient = MockClient((request) async {
        expect(request.url.toString(), ApiConfig.uploads);
        expect(request.method, 'POST');
        expect(request.headers['authorization'], contains('test_token'));

        return http.Response(
          jsonEncode({
            'success': true,
            'message': 'File uploaded successfully.',
            'url': '/uploads/1792817691073-test.pdf',
            'filename': '1792817691073-test.pdf',
            'originalname': 'test.pdf',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final tokenStorage = TokenStorage();
      await tokenStorage.savetoken('test_token');

      final service = DocumentUploadService(
        client: mockClient,
        tokenStorage: tokenStorage,
        useCloudflareR2: false,
      );

      final result = await service.uploadFile(
        fileName: 'test.pdf',
        bytes: utf8.encode('PDF Content'),
      );

      expect(result, '/uploads/1792817691073-test.pdf');
    });

    test('uploadMultipleFiles sends files[] and bookingId in multipart request', () async {
      http.MultipartRequest? capturedRequest;

      final mockClient = MockClient.streaming((request, bodyStream) async {
        if (request is http.MultipartRequest) {
          capturedRequest = request;
        }
        final bodyBytes = utf8.encode(jsonEncode({
          'success': true,
          'files': [
            {
              'url': '/uploads/file1.pdf',
              'filename': 'file1.pdf',
            },
            {
              'url': '/uploads/file2.png',
              'filename': 'file2.png',
            },
          ],
        }));
        return http.StreamedResponse(
          Stream.value(bodyBytes),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final tokenStorage = TokenStorage();
      await tokenStorage.savetoken('test_token');

      final service = DocumentUploadService(
        client: mockClient,
        tokenStorage: tokenStorage,
        useCloudflareR2: false,
      );

      final results = await service.uploadMultipleFiles(
        files: [
          UploadFileData(
            fileName: 'file1.pdf',
            bytes: utf8.encode('content 1'),
          ),
          UploadFileData(
            fileName: 'file2.png',
            bytes: utf8.encode('content 2'),
          ),
        ],
        bookingId: '101',
      );

      expect(results, ['/uploads/file1.pdf', '/uploads/file2.png']);
      expect(capturedRequest, isNotNull);
      expect(capturedRequest!.fields['bookingId'], '101');
      expect(capturedRequest!.files.length, 2);
      expect(capturedRequest!.files[0].field, 'files');
      expect(capturedRequest!.files[0].filename, 'file1.pdf');
      expect(capturedRequest!.files[1].field, 'files');
      expect(capturedRequest!.files[1].filename, 'file2.png');
    });

    test('uploadFile passes bookingId correctly', () async {
      http.MultipartRequest? capturedRequest;

      final mockClient = MockClient.streaming((request, bodyStream) async {
        if (request is http.MultipartRequest) {
          capturedRequest = request;
        }
        final bodyBytes = utf8.encode(jsonEncode({
          'success': true,
          'urls': ['/uploads/booking_doc.pdf'],
        }));
        return http.StreamedResponse(
          Stream.value(bodyBytes),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final service = DocumentUploadService(
        client: mockClient,
        useCloudflareR2: false,
      );
      final result = await service.uploadFile(
        fileName: 'booking_doc.pdf',
        bytes: utf8.encode('PDF Content'),
        bookingId: 42,
      );

      expect(result, '/uploads/booking_doc.pdf');
      expect(capturedRequest, isNotNull);
      expect(capturedRequest!.fields['bookingId'], '42');
    });

    test('uploadFile returns null on server failure status code', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({'error': 'Server error'}),
          500,
        );
      });

      final tokenStorage = TokenStorage();
      final service = DocumentUploadService(
        client: mockClient,
        tokenStorage: tokenStorage,
        useCloudflareR2: false,
      );

      final result = await service.uploadFile(
        fileName: 'test.pdf',
        bytes: utf8.encode('PDF Content'),
      );

      expect(result, isNull);
    });

    test('uploadFile returns null when bytes and path are missing', () async {
      final tokenStorage = TokenStorage();
      final service = DocumentUploadService(tokenStorage: tokenStorage);

      final result = await service.uploadFile(
        fileName: 'test.pdf',
      );

      expect(result, isNull);
    });
  });

  group('CloudflareR2Service & R2 DocumentUploadService Tests', () {
    test('uploadBytes signs PUT request with AWS4-HMAC-SHA256 and returns public R2 URL', () async {
      late http.Request captured;
      final mockClient = MockClient((request) async {
        captured = request;
        return http.Response('', 200);
      });

      final r2 = CloudflareR2Service(client: mockClient);
      final url = await r2.uploadBytes(
        fileName: 'floor plan.pdf',
        bytes: utf8.encode('PDF bytes'),
        bookingId: 101,
        now: DateTime.utc(2026, 11, 27, 6, 30, 0),
      );

      expect(captured.method, 'PUT');
      expect(
        captured.url.host,
        '538b13d4d239da205337637dc6b57ff0.r2.cloudflarestorage.com',
      );
      expect(
        captured.url.path,
        startsWith('/fitmate/bookings/101/'),
      );
      expect(
        captured.url.path,
        endsWith('-floor_plan.pdf'),
      );
      expect(captured.headers['Content-Type'], 'application/pdf');
      expect(
        captured.headers['Authorization'],
        startsWith(
          'AWS4-HMAC-SHA256 Credential=e03db918f8e9c56ce1ca9e546857303d/20261127/auto/s3/aws4_request,',
        ),
      );
      expect(
        url,
        startsWith(
          'https://pub-7e4ef770746c41c8a946155b5cce2675.r2.dev/bookings/101/',
        ),
      );
    });

    test('DocumentUploadService uses Cloudflare R2 by default', () async {
      final mockClient = MockClient((request) async {
        expect(request.method, 'PUT');
        expect(request.url.host, contains('.r2.cloudflarestorage.com'));
        return http.Response('', 200);
      });

      final service = DocumentUploadService(client: mockClient);
      final url = await service.uploadFile(
        fileName: 'site_photo.png',
        bytes: [1, 2, 3, 4],
      );

      expect(
        url,
        startsWith(
          'https://pub-7e4ef770746c41c8a946155b5cce2675.r2.dev/bookings/',
        ),
      );
      expect(url, endsWith('-site_photo.png'));
    });

    test('resolveDocumentUrl handles R2 URLs, bare keys, and legacy /uploads paths', () {
      expect(
        CloudflareR2Service.resolveDocumentUrl(
          'https://pub-7e4ef770746c41c8a946155b5cce2675.r2.dev/bookings/doc.pdf',
        ),
        'https://pub-7e4ef770746c41c8a946155b5cce2675.r2.dev/bookings/doc.pdf',
      );
      expect(
        CloudflareR2Service.resolveDocumentUrl('bookings/101/doc.pdf'),
        'https://pub-7e4ef770746c41c8a946155b5cce2675.r2.dev/bookings/101/doc.pdf',
      );
      expect(
        CloudflareR2Service.resolveDocumentUrl('/uploads/legacy.pdf'),
        '${ApiConfig.baseUrl}/uploads/legacy.pdf',
      );
    });
  });
}
