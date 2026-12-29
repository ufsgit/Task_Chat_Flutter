import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:task_chat/login_page/token_storage.dart';
import '../../api/api.dart';
import '../../api/authenticated_client.dart';
import '../model/state_model.dart';

/// ViewModel managing state, API fetching, and selection for State dropdown.
class StateViewModel extends ChangeNotifier {
  final http.Client _client;
  final bool _isInternalClient;

  bool _isLoading = false;
  String? _errorMessage;
  List<StateItem> _states = [];
  StateItem? _selectedState;

  StateViewModel({
    http.Client? client,
    StateItem? initialState,
    String? initialStateName,
  }) : _client = client ?? AuthenticatedClient(),
       _isInternalClient = client == null {
    if (initialState != null) {
      _selectedState = initialState;
    } else if (initialStateName != null && initialStateName.isNotEmpty) {
      selectStateByName(initialStateName);
    }
  }

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<StateItem> get states => _states;
  StateItem? get selectedState => _selectedState;
  int? get selectedStateId => _selectedState?.id;
  String? get selectedStateName => _selectedState?.name;

  /// Fetches state listings from ApiConfig.state and defaults to Kerala if none selected.
  Future<void> fetchStates() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final uri = Uri.parse(ApiConfig.state);
      final headers = await TokenStorage().authHeaders();

      final response = await _client
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 10));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        final parsed = StateDropdownResponse.fromJson(decoded);
        if (parsed.data.isNotEmpty) {
          _states = parsed.data;

          if (_selectedState != null) {
            final targetId = _selectedState!.id;
            final targetName = _selectedState!.name.trim().toLowerCase();
            final match = _states.where((s) {
              if (targetId > 0 && s.id == targetId) return true;
              if (targetName.isNotEmpty &&
                  s.name.trim().toLowerCase() == targetName) {
                return true;
              }
              return false;
            }).firstOrNull;
            if (match != null) {
              _selectedState = match;
            }
          } else {
            _selectedState =
                _states
                    .where((s) => s.name.trim().toLowerCase() == 'kerala')
                    .firstOrNull ??
                _states.first;
          }
        }
      } else {
        _errorMessage = 'Failed to load states (${response.statusCode})';
      }
    } catch (e) {
      _errorMessage = 'Network error: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Sets the currently selected state.
  void selectState(StateItem? state) {
    if (_selectedState != state) {
      _selectedState = state;
      notifyListeners();
    }
  }

  /// Selects state matching given name (case-insensitive).
  void selectStateByName(String? name) {
    if (name == null || name.trim().isEmpty) {
      return;
    }
    final trimmed = name.trim().toLowerCase();
    final match = _states
        .where((s) => s.name.trim().toLowerCase() == trimmed)
        .firstOrNull;
    if (match != null) {
      selectState(match);
    } else {
      selectState(StateItem(id: 0, name: name.trim()));
    }
  }

  /// Selects state by ID.
  void selectStateById(int? id) {
    if (id == null) {
      selectState(null);
      return;
    }
    final match = _states.where((s) => s.id == id).firstOrNull;
    if (match != null) {
      selectState(match);
    } else if (id > 0) {
      selectState(StateItem(id: id, name: ''));
    }
  }

  @override
  void dispose() {
    if (_isInternalClient) {
      _client.close();
    }
    super.dispose();
  }
}
