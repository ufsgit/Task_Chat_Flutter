/// Model representing an individual state dropdown item.
class StateItem {
  final int id;
  final String name;

  const StateItem({required this.id, required this.name});

  factory StateItem.fromJson(Map<String, dynamic> json) {
    return StateItem(
      id: json['id'] is int
          ? json['id'] as int
          : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      name: (json['name'] ?? json['stateName'] ?? json['state_name'])
              ?.toString() ??
          '',
    );
  }

  Map<String, dynamic> toJson() => {'id': id, 'name': name};

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StateItem &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name;

  @override
  int get hashCode => id.hashCode ^ name.hashCode;

  @override
  String toString() => 'StateItem(id: $id, name: $name)';
}

/// Model representing the API response for state dropdown listing.
class StateDropdownResponse {
  final String type;
  final int count;
  final List<StateItem> data;

  const StateDropdownResponse({
    required this.type,
    required this.count,
    required this.data,
  });

  factory StateDropdownResponse.fromJson(dynamic json) {
    final List<dynamic> rawList;
    if (json is List) {
      rawList = json;
    } else if (json is Map<String, dynamic>) {
      final candidate = json['data'] ?? json['states'];
      rawList = candidate is List ? candidate : const [];
    } else {
      rawList = const [];
    }

    final items = rawList
        .whereType<Map<String, dynamic>>()
        .map(StateItem.fromJson)
        .where((item) => item.name.trim().isNotEmpty)
        .toList();

    return StateDropdownResponse(
      type: json is Map<String, dynamic> ? (json['type']?.toString() ?? '') : '',
      count: json is Map<String, dynamic>
          ? (json['count'] is int
                ? json['count'] as int
                : int.tryParse(json['count']?.toString() ?? '0') ??
                      items.length)
          : items.length,
      data: items,
    );
  }
}
