/// Model representing a Dealer user returned by /api/users.
class DealerModel {
  final int id;
  final String name;
  final String username;
  final String role;
  final String? phone;
  final String? email;
  final String? address;
  final int? stateId;
  final String? stateName;
  final int? districtId;
  final String? districtName;
  final bool isActive;

  const DealerModel({
    required this.id,
    required this.name,
    required this.username,
    required this.role,
    this.phone,
    this.email,
    this.address,
    this.stateId,
    this.stateName,
    this.districtId,
    this.districtName,
    required this.isActive,
  });

  static int? _parseInt(dynamic value) {
    if (value is int) return value;
    if (value == null) return null;
    return int.tryParse(value.toString());
  }

  static bool _parseIsActive(dynamic value) {
    if (value is bool) return value;
    if (value is int) return value == 1;
    if (value is String) {
      final lower = value.trim().toLowerCase();
      return lower == '1' || lower == 'true' || lower == 'active';
    }
    return false;
  }

  factory DealerModel.fromJson(Map<String, dynamic> json) {
    return DealerModel(
      id: _parseInt(json['id']) ?? 0,
      name: json['name']?.toString() ?? '',
      username: json['username']?.toString() ?? '',
      role: json['role']?.toString() ?? '',
      phone: json['phone']?.toString(),
      email: json['email']?.toString(),
      address: json['address']?.toString(),
      stateId: _parseInt(json['stateId'] ?? json['state_id']),
      stateName: (json['stateName'] ?? json['state_name'])?.toString(),
      districtId: _parseInt(json['districtId'] ?? json['district_id']),
      districtName: (json['districtName'] ?? json['district_name'])?.toString(),
      isActive: _parseIsActive(json['isActive'] ?? json['is_active']),
    );
  }

  DealerModel copyWith({
    int? id,
    String? name,
    String? username,
    String? role,
    String? phone,
    String? email,
    String? address,
    int? stateId,
    String? stateName,
    int? districtId,
    String? districtName,
    bool? isActive,
  }) {
    return DealerModel(
      id: id ?? this.id,
      name: name ?? this.name,
      username: username ?? this.username,
      role: role ?? this.role,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      address: address ?? this.address,
      stateId: stateId ?? this.stateId,
      stateName: stateName ?? this.stateName,
      districtId: districtId ?? this.districtId,
      districtName: districtName ?? this.districtName,
      isActive: isActive ?? this.isActive,
    );
  }
}

/// Paginated response model for GET /api/users?role=dealer.
class DealerListResponse {
  final List<DealerModel> dealers;
  final int page;
  final int limit;
  final int totalPages;

  const DealerListResponse({
    required this.dealers,
    required this.page,
    required this.limit,
    required this.totalPages,
  });

  factory DealerListResponse.fromJson(dynamic decoded) {
    final List<dynamic> rawList;
    int page = 1;
    int limit = 10;
    int totalPages = 1;

    if (decoded is List) {
      rawList = decoded;
    } else if (decoded is Map<String, dynamic>) {
      final candidate = decoded['data'] ?? decoded['users'];
      rawList = candidate is List ? candidate : const [];

      final pagination = decoded['pagination'];
      if (pagination is Map<String, dynamic>) {
        page = DealerModel._parseInt(pagination['page']) ?? 1;
        limit = DealerModel._parseInt(pagination['limit']) ?? 10;
        totalPages = DealerModel._parseInt(pagination['totalPages']) ?? 1;
      } else {
        page = DealerModel._parseInt(decoded['page']) ?? 1;
        limit = DealerModel._parseInt(decoded['limit']) ?? 10;
        totalPages = DealerModel._parseInt(decoded['totalPages']) ?? 1;
      }
    } else {
      rawList = const [];
    }

    final dealers = rawList
        .whereType<Map<String, dynamic>>()
        .map(DealerModel.fromJson)
        .toList();

    return DealerListResponse(
      dealers: dealers,
      page: page,
      limit: limit,
      totalPages: totalPages,
    );
  }
}

/// Request payload for POST /api/users (Create Dealer).
class CreateDealerRequest {
  final String name;
  final String username;
  final String password;
  final String phone;
  final String email;
  final String address;
  final int stateId;
  final int districtId;

  const CreateDealerRequest({
    required this.name,
    required this.username,
    required this.password,
    required this.phone,
    required this.email,
    required this.address,
    required this.stateId,
    required this.districtId,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'username': username,
        'password': password,
        'role': 'dealer',
        'phone': phone,
        'email': email,
        'address': address,
        'stateId': stateId,
        'districtId': districtId,
      };
}

/// Request payload for PUT /api/users/:id (Edit Dealer).
class UpdateDealerRequest {
  final String name;
  final String username;
  final String? password;
  final String phone;
  final String email;
  final String address;
  final int stateId;
  final int districtId;

  const UpdateDealerRequest({
    required this.name,
    required this.username,
    this.password,
    required this.phone,
    required this.email,
    required this.address,
    required this.stateId,
    required this.districtId,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'username': username,
        if (password != null && password!.isNotEmpty) 'password': password,
        'role': 'dealer',
        'phone': phone,
        'email': email,
        'address': address,
        'stateId': stateId,
        'districtId': districtId,
      };
}
