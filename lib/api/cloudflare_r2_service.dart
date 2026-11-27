import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'api.dart';

/// Client for uploading and resolving documents in Cloudflare R2 (S3-compatible API).
class CloudflareR2Service {
  static const String accountId = '538b13d4d239da205337637dc6b57ff0';
  static const String bucket = 'fitmate';
  static const String publicBaseUrl =
      'https://pub-7e4ef770746c41c8a946155b5cce2675.r2.dev';
  static const String accessKeyId = 'e03db918f8e9c56ce1ca9e546857303d';
  static const String secretAccessKey =
      'ac21e289caad75d25edb8c7df69f7771649786521eeb2252c7e81c541733046c';

  static String get endpointHost => '$accountId.r2.cloudflarestorage.com';

  final http.Client _client;
  final bool _isInternalClient;

  CloudflareR2Service({http.Client? client})
    : _client = client ?? http.Client(),
      _isInternalClient = client == null;

  void close() {
    if (_isInternalClient) {
      _client.close();
    }
  }

  /// Resolves a stored document path or URL for display/preview.
  /// - Full `http(s)://` URLs (including R2 public URLs) are returned as-is.
  /// - Legacy `/uploads/...` paths resolve against [ApiConfig.baseUrl].
  /// - Bare R2 object keys resolve against [publicBaseUrl].
  static String resolveDocumentUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return trimmed;
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    if (trimmed.startsWith('/uploads/')) {
      return '${ApiConfig.baseUrl}$trimmed';
    }
    final normalizedKey = trimmed.replaceFirst(RegExp(r'^/+'), '');
    return '$publicBaseUrl/$normalizedKey';
  }

  /// Uploads raw [bytes] to Cloudflare R2 and returns the public R2 URL on success,
  /// or `null` if the upload fails.
  Future<String?> uploadBytes({
    required String fileName,
    required List<int> bytes,
    dynamic bookingId,
    DateTime? now,
  }) async {
    if (bytes.isEmpty) return null;

    final utcNow = (now ?? DateTime.now()).toUtc();
    final cleanName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final prefix = (bookingId != null && bookingId.toString().trim().isNotEmpty)
        ? 'bookings/${bookingId.toString().trim()}'
        : 'bookings';
    final objectKey =
        '$prefix/${utcNow.millisecondsSinceEpoch}-$cleanName';

    final uri = Uri.https(endpointHost, '/$bucket/$objectKey');
    final contentType = _mimeTypeForName(fileName);
    final payloadHash = sha256.convert(bytes).toString();

    final amzDate = _formatAmzDate(utcNow);
    final dateStamp = amzDate.substring(0, 8);

    final canonicalUri = '/$bucket/$objectKey';
    final canonicalHeaders =
        'content-type:$contentType\n'
        'host:$endpointHost\n'
        'x-amz-content-sha256:$payloadHash\n'
        'x-amz-date:$amzDate\n';
    const signedHeaders = 'content-type;host;x-amz-content-sha256;x-amz-date';

    final canonicalRequest =
        'PUT\n'
        '$canonicalUri\n'
        '\n'
        '$canonicalHeaders\n'
        '$signedHeaders\n'
        '$payloadHash';

    final credentialScope = '$dateStamp/auto/s3/aws4_request';
    final stringToSign =
        'AWS4-HMAC-SHA256\n'
        '$amzDate\n'
        '$credentialScope\n'
        '${sha256.convert(utf8.encode(canonicalRequest))}';

    final signingKey = _deriveSigningKey(secretAccessKey, dateStamp);
    final signature = Hmac(sha256, signingKey)
        .convert(utf8.encode(stringToSign))
        .toString();

    final authorization =
        'AWS4-HMAC-SHA256 Credential=$accessKeyId/$credentialScope, '
        'SignedHeaders=$signedHeaders, '
        'Signature=$signature';

    try {
      final response = await _client
          .put(
            uri,
            headers: {
              'Content-Type': contentType,
              'x-amz-content-sha256': payloadHash,
              'x-amz-date': amzDate,
              'Authorization': authorization,
            },
            body: bytes,
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return '$publicBaseUrl/$objectKey';
      }
      debugPrint(
        'Cloudflare R2 upload failed (${response.statusCode}): ${response.body}',
      );
    } catch (e) {
      debugPrint('Cloudflare R2 upload exception: $e');
    }
    return null;
  }

  static List<int> _deriveSigningKey(String secretKey, String dateStamp) {
    final kDate = _hmac(utf8.encode('AWS4$secretKey'), dateStamp);
    final kRegion = _hmac(kDate, 'auto');
    final kService = _hmac(kRegion, 's3');
    return _hmac(kService, 'aws4_request');
  }

  static List<int> _hmac(List<int> key, String message) {
    return Hmac(sha256, key).convert(utf8.encode(message)).bytes;
  }

  static String _formatAmzDate(DateTime utc) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${utc.year}${two(utc.month)}${two(utc.day)}'
        'T${two(utc.hour)}${two(utc.minute)}${two(utc.second)}Z';
  }

  static String _mimeTypeForName(String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    if (lower.endsWith('.pdf')) return 'application/pdf';
    if (lower.endsWith('.doc')) return 'application/msword';
    if (lower.endsWith('.docx')) {
      return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
    }
    return 'application/octet-stream';
  }
}
