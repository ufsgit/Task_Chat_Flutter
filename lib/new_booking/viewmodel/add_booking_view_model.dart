import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:task_chat/login_page/token_storage.dart';
import '../../api/api.dart';
import '../../api/authenticated_client.dart';
import 'area_view_model.dart';
import 'district_view_model.dart';
import '../model/add_booking_model.dart';
import 'state_view_model.dart';

/// Result state returned after attempting to save a booking.
class SaveBookingResult {
  final bool isSuccess;
  final String? errorMessage;
  final Map<String, dynamic>? data;

  const SaveBookingResult.success([this.data])
      : isSuccess = true,
        errorMessage = null;

  const SaveBookingResult.failure(this.errorMessage)
      : isSuccess = false,
        data = null;
}

/// ViewModel managing state, validation, and API submission for creating a new booking.
class AddBookingViewModel extends ChangeNotifier {
  final http.Client _client;
  final bool _isInternalClient;
  final AreaViewModel areaViewModel;
  final DistrictViewModel districtViewModel;
  final StateViewModel stateViewModel;
  final bool _isInternalAreaViewModel;
  final bool _isInternalDistrictViewModel;
  final bool _isInternalStateViewModel;

  bool _isSubmitting = false;
  String? _errorMessage;

  AddBookingViewModel({
    http.Client? client,
    AreaViewModel? areaViewModel,
    DistrictViewModel? districtViewModel,
    StateViewModel? stateViewModel,
  })  : _client = client ?? AuthenticatedClient(),
        _isInternalClient = client == null,
        _isInternalAreaViewModel = areaViewModel == null,
        _isInternalDistrictViewModel = districtViewModel == null,
        _isInternalStateViewModel = stateViewModel == null,
        areaViewModel = areaViewModel ?? AreaViewModel(client: client),
        districtViewModel =
            districtViewModel ?? DistrictViewModel(client: client),
        stateViewModel = stateViewModel ?? StateViewModel(client: client);

  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;
  http.Client get client => _client;

  /// Checks whether a mobile number is a valid 10-digit number
  /// (optionally prefixed with country code 91 or leading 0).
  static bool isValidMobile(String mobile) {
    final digits = mobile.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 10) {
      return true;
    }
    if (digits.length == 11 && digits.startsWith('0')) {
      return true;
    }
    if (digits.length == 12 && digits.startsWith('91')) {
      return true;
    }
    return false;
  }

  /// Checks whether [url] is a valid http/https URL link.
  static bool isValidUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return true;
    final uri = Uri.tryParse(trimmed);
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty &&
        uri.host.contains('.');
  }

  /// Validates lead form input before submitting.
  String? validate(LeadFormData data) {
    if (data.name.trim().isEmpty) {
      return 'Please enter customer name';
    }
    final cleanMobile = data.mobile.trim();
    if (cleanMobile.isEmpty) {
      return 'Please enter mobile number';
    }
    if (!isValidMobile(cleanMobile)) {
      return 'Please enter a valid 10-digit mobile number';
    }
    if (data.address.trim().isEmpty) {
      return 'Please enter address';
    }
    if (data.areaId == null ||
        data.areaName == null ||
        data.areaName!.trim().isEmpty) {
      return 'Please select an area';
    }
    final cleanMapLink = data.mapLink?.trim() ?? '';
    if (cleanMapLink.isNotEmpty && !isValidUrl(cleanMapLink)) {
      return 'Please enter a valid location link';
    }
    return null;
  }

  /// Sends the booking data to POST ApiConfig.bookings.
  Future<SaveBookingResult> saveBooking(LeadFormData formData) async {
    if (_isSubmitting) {
      return const SaveBookingResult.failure('Submission already in progress');
    }

    final validationError = validate(formData);
    if (validationError != null) {
      _errorMessage = validationError;
      notifyListeners();
      return SaveBookingResult.failure(validationError);
    }

    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final headers = await TokenStorage().authHeaders(includeContentType: true);
      final uri = Uri.parse(ApiConfig.bookings);

      final payload = formData.toJson();

      final response = await _client
          .post(
            uri,
            headers: headers,
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        Map<String, dynamic>? responseData;
        try {
          if (response.body.isNotEmpty) {
            final decoded = jsonDecode(response.body);
            if (decoded is Map<String, dynamic>) {
              responseData = decoded;
            }
          }
        } catch (_) {}

        _isSubmitting = false;
        notifyListeners();
        return SaveBookingResult.success(responseData);
      } else {
        String errorMsg = 'Failed to save booking (${response.statusCode})';
        try {
          if (response.body.isNotEmpty) {
            final decoded = jsonDecode(response.body);
            if (decoded is Map<String, dynamic>) {
              errorMsg = decoded['error']?.toString() ??
                  decoded['message']?.toString() ??
                  errorMsg;
            }
          }
        } catch (_) {}

        _errorMessage = errorMsg;
        _isSubmitting = false;
        notifyListeners();
        return SaveBookingResult.failure(errorMsg);
      }
    } catch (e) {
      final errorMsg = 'Network error: $e';
      _errorMessage = errorMsg;
      _isSubmitting = false;
      notifyListeners();
      return const SaveBookingResult.failure('Connection error');
    }
  }

  @override
  void dispose() {
    if (_isInternalClient) {
      _client.close();
    }
    if (_isInternalAreaViewModel) {
      areaViewModel.dispose();
    }
    if (_isInternalDistrictViewModel) {
      districtViewModel.dispose();
    }
    if (_isInternalStateViewModel) {
      stateViewModel.dispose();
    }
    super.dispose();
  }
}
