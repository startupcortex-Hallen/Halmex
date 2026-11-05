enum AssistantRole { user, assistant }

class AssistantMessage {
  const AssistantMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.createdAt,
  });

  final String id;
  final AssistantRole role;
  final String content;
  final DateTime createdAt;

  Map<String, dynamic> toMap() => {
        'id': id,
        'role': role.name,
        'content': content,
        'created_at': createdAt.toIso8601String(),
      };

  factory AssistantMessage.fromMap(Map<String, dynamic> map) => AssistantMessage(
        id: map['id'] as String? ?? '',
        role: map['role'] == 'assistant' ? AssistantRole.assistant : AssistantRole.user,
        content: map['content'] as String? ?? '',
        createdAt: DateTime.tryParse(map['created_at'] as String? ?? '') ?? DateTime.now(),
      );
}
