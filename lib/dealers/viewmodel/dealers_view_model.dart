import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../api/api.dart';
import '../../api/authenticated_client.dart';
import '../../login_page/token_storage.dart';
import '../model/dealer_model.dart';

/// Result returned by dealer create, update, and status toggle operations.
class DealerActionResult {
  final bool isSuccess;
  final String? errorMessage;
  final DealerModel? dealer;

  const DealerActionResult.success([this.dealer])
    : isSuccess = true,
      errorMessage = null;

  const DealerActionResult.failure(this.errorMessage)
    : isSuccess = false,
      dealer = null;
}

/// ViewModel managing dealer listing, search, creation, editing, and status toggling.
class DealersViewModel extends ChangeNotifier {
  final http.Client _client;
  final bool _isInternalClient;
  final TokenStorage _tokenStorage;
  final TextEditingController searchController;
  final Duration debounceDuration;

  Timer? _searchDebounce;
  int _fetchGeneration = 0;

  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _isSubmitting = false;
  int? _togglingDealerId;
  String? _errorMessage;
  String _searchQuery = '';
  int _currentPage = 1;
  int _totalPages = 1;
  static const int _pageLimit = 10;

  List<DealerModel> _dealers = [];

  DealersViewModel({
    http.Client? client,
    TokenStorage? tokenStorage,
    TextEditingController? searchController,
    Duration? debounceDuration,
  }) : _client = client ?? AuthenticatedClient(),
       _isInternalClient = client == null,
       _tokenStorage = tokenStorage ?? TokenStorage(),
       searchController = searchController ?? TextEditingController(),
       debounceDuration =
           debounceDuration ??
           (TokenStorage.isTestEnvironment
               ? Duration.zero
               : const Duration(milliseconds: 350));

  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get isSubmitting => _isSubmitting;
  int? get togglingDealerId => _togglingDealerId;
  String? get errorMessage => _errorMessage;
  List<DealerModel> get dealers => _dealers;
  bool get hasMore => _currentPage < _totalPages;

  /// Debounced handler for the search input field.
  void onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchQuery = value.trim();
    if (debounceDuration == Duration.zero) {
      fetchDealers();
      return;
    }
    _searchDebounce = Timer(debounceDuration, () {
      fetchDealers();
    });
  }

  /// Fetches dealers from `GET /api/users?role=dealer&page=1&limit=10&search=<keyword>`.
  Future<void> fetchDealers({bool loadMore = false}) async {
    if (loadMore) {
      if (_isLoadingMore || _isLoading || !hasMore) return;
      _isLoadingMore = true;
    } else {
      _currentPage = 1;
      _isLoading = true;
      _errorMessage = null;
    }
    notifyListeners();

    final generation = ++_fetchGeneration;
    final targetPage = loadMore ? _currentPage + 1 : 1;

    try {
      final params = <String, String>{
        'role': 'dealer',
        'page': targetPage.toString(),
        'limit': _pageLimit.toString(),
        if (_searchQuery.isNotEmpty) 'search': _searchQuery,
      };
      final uri = Uri.parse(ApiConfig.dealer).replace(queryParameters: params);
      final headers = await _tokenStorage.authHeaders();

      final response = await _client
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 12));

      if (generation != _fetchGeneration) return;

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        final parsed = DealerListResponse.fromJson(decoded);
        if (loadMore) {
          _dealers = [..._dealers, ...parsed.dealers];
        } else {
          _dealers = parsed.dealers;
        }
        _currentPage = parsed.page;
        _totalPages = parsed.totalPages;
        _errorMessage = null;
      } else {
        _errorMessage = _extractErrorMessage(
          response.body,
          'Failed to load dealers (${response.statusCode})',
        );
      }
    } catch (e) {
      if (generation != _fetchGeneration) return;
      _errorMessage = 'Network error: $e';
    } finally {
      if (generation == _fetchGeneration) {
        _isLoading = false;
        _isLoadingMore = false;
        notifyListeners();
      }
    }
  }

  /// Creates a dealer via POST /api/users.
  Future<DealerActionResult> createDealer(CreateDealerRequest request) async {
    if (_isSubmitting) {
      return const DealerActionResult.failure('Request already in progress');
    }

    _isSubmitting = true;
    notifyListeners();

    try {
      final uri = Uri.parse(ApiConfig.dealer);
      final headers = await _tokenStorage.authHeaders(includeContentType: true);
      final response = await _client
          .post(uri, headers: headers, body: jsonEncode(request.toJson()))
          .timeout(const Duration(seconds: 12));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        DealerModel? created;
        if (response.body.isNotEmpty) {
          final decoded = jsonDecode(response.body);
          if (decoded is Map<String, dynamic>) {
            final data = decoded['data'] ?? decoded['user'] ?? decoded;
            if (data is Map<String, dynamic>) {
              created = DealerModel.fromJson(data);
            }
          }
        }
        await fetchDealers();
        return DealerActionResult.success(created);
      }

      return DealerActionResult.failure(
        _extractErrorMessage(
          response.body,
          'Failed to create dealer (${response.statusCode})',
        ),
      );
    } catch (e) {
      return DealerActionResult.failure('Network error: $e');
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  /// Updates an existing dealer via PUT /api/users/:id.
  Future<DealerActionResult> updateDealer(
    int id,
    UpdateDealerRequest request,
  ) async {
    if (_isSubmitting) {
      return const DealerActionResult.failure('Request already in progress');
    }

    _isSubmitting = true;
    notifyListeners();

    try {
      final uri = Uri.parse('${ApiConfig.dealer}/$id');
      final headers = await _tokenStorage.authHeaders(includeContentType: true);
      final response = await _client
          .put(uri, headers: headers, body: jsonEncode(request.toJson()))
          .timeout(const Duration(seconds: 12));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        DealerModel? updated;
        if (response.body.isNotEmpty) {
          final decoded = jsonDecode(response.body);
          if (decoded is Map<String, dynamic>) {
            final data = decoded['data'] ?? decoded['user'] ?? decoded;
            if (data is Map<String, dynamic>) {
              updated = DealerModel.fromJson(data);
            }
          }
        }
        await fetchDealers();
        return DealerActionResult.success(updated);
      }

      return DealerActionResult.failure(
        _extractErrorMessage(
          response.body,
          'Failed to update dealer (${response.statusCode})',
        ),
      );
    } catch (e) {
      return DealerActionResult.failure('Network error: $e');
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  /// Activates or deactivates a dealer via PATCH /api/users/:id/status.
  Future<DealerActionResult> toggleDealerStatus(DealerModel dealer) async {
    if (_togglingDealerId != null) {
      return const DealerActionResult.failure('Status update in progress');
    }

    _togglingDealerId = dealer.id;
    notifyListeners();

    final nextActive = !dealer.isActive;
    try {
      final uri = Uri.parse('${ApiConfig.dealer}/${dealer.id}/status');
      final headers = await _tokenStorage.authHeaders(includeContentType: true);
      final response = await _client
          .patch(
            uri,
            headers: headers,
            body: jsonEncode({'isActive': nextActive}),
          )
          .timeout(const Duration(seconds: 12));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final idx = _dealers.indexWhere((d) => d.id == dealer.id);
        final updated = dealer.copyWith(isActive: nextActive);
        if (idx != -1) {
          _dealers = List<DealerModel>.from(_dealers)..[idx] = updated;
        }
        return DealerActionResult.success(updated);
      }

      return DealerActionResult.failure(
        _extractErrorMessage(
          response.body,
          'Failed to update status (${response.statusCode})',
        ),
      );
    } catch (e) {
      return DealerActionResult.failure('Network error: $e');
    } finally {
      _togglingDealerId = null;
      notifyListeners();
    }
  }

  String _extractErrorMessage(String body, String defaultMsg) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final msg = decoded['message'] ?? decoded['error'];
        if (msg != null && msg.toString().trim().isNotEmpty) {
          return msg.toString().trim();
        }
      }
    } catch (_) {}
    return defaultMsg;
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    searchController.dispose();
    if (_isInternalClient) {
      _client.close();
    }
    super.dispose();
  }
}
