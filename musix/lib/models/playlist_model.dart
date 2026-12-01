import 'dart:convert';

class UserPlaylist {
  final String id;
  final String name;
  final List<int> songIds;
  final int colorIndex;
  final int createdAt;

  const UserPlaylist({
    required this.id,
    required this.name,
    required this.songIds,
    required this.colorIndex,
    required this.createdAt,
  });

  UserPlaylist copyWith({
    String? name,
    List<int>? songIds,
    int? colorIndex,
  }) {
    return UserPlaylist(
      id: id,
      name: name ?? this.name,
      songIds: songIds ?? this.songIds,
      colorIndex: colorIndex ?? this.colorIndex,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'songIds': songIds,
        'colorIndex': colorIndex,
        'createdAt': createdAt,
      };

  factory UserPlaylist.fromJson(Map<String, dynamic> json) {
    return UserPlaylist(
      id: json['id'] as String,
      name: json['name'] as String,
      songIds: (json['songIds'] as List<dynamic>).map((e) => e as int).toList(),
      colorIndex: (json['colorIndex'] as int?) ?? 0,
      createdAt: (json['createdAt'] as int?) ?? 0,
    );
  }

  static String encodeList(List<UserPlaylist> playlists) =>
      jsonEncode(playlists.map((p) => p.toJson()).toList());

  static List<UserPlaylist> decodeList(String raw) {
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((item) => UserPlaylist.fromJson(item as Map<String, dynamic>))
        .toList();
  }
}