import os

comment_model_path = 'lib/core/models/community_comment.dart'
topic_page_path = 'lib/features/community/community_topic_page.dart'

# 1. Update CommunityComment Model
comment_code = """class CommunityComment {
  final String id;
  final String topicId;
  final String userId;
  final String text;
  final DateTime createdAt;
  final String? voicePath;
  final Map<String, List<String>> reactions;

  const CommunityComment({
    required this.id,
    required this.topicId,
    required this.userId,
    required this.text,
    required this.createdAt,
    this.voicePath,
    this.reactions = const {},
  });

  CommunityComment copyWith({
    String? id,
    String? topicId,
    String? userId,
    String? text,
    DateTime? createdAt,
    String? voicePath,
    Map<String, List<String>>? reactions,
  }) {
    return CommunityComment(
      id: id ?? this.id,
      topicId: topicId ?? this.topicId,
      userId: userId ?? this.userId,
      text: text ?? this.text,
      createdAt: createdAt ?? this.createdAt,
      voicePath: voicePath ?? this.voicePath,
      reactions: reactions ?? this.reactions,
    );
  }
}
"""

with open(comment_model_path, 'w') as f:
    f.write(comment_code)
print("✅ CommunityComment model updated.")

# 2. Update CommunityTopicPage (Comments UI)
if os.path.exists(topic_page_path):
    with open(topic_page_path, 'r') as f:
        topic_ui = f.read()

    # Add imports if missing
    if 'dudivo_reaction_picker.dart' not in topic_ui:
        topic_ui = topic_ui.replace(
            "import '../../core/services/voice_note_service.dart';", 
            "import '../../core/services/voice_note_service.dart';\nimport '../../core/widgets/dudivo_reaction_picker.dart';\nimport '../../core/widgets/dudivo_reaction_bar.dart';"
        )

    # Replace the Row containing Reply/Like with the new Bar + Picker
    old_row = """                                  Row(
                                    children: [
                                      InkWell(
                                        onTap: () => _replyTo(authorName),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                                          child: Text('Reply', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: scheme.primary)),
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      InkWell(
                                        onTap: () {
                                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Liked comment ❤️')));
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                                          child: Row(
                                            children: [
                                              Icon(Icons.favorite_border_rounded, size: 14, color: scheme.onSurfaceVariant),
                                              const SizedBox(width: 4),
                                              Text('Like', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: scheme.onSurfaceVariant)),
                                            ]
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),"""

    new_row = """                                  InkWell(
                                    onTap: () => _replyTo(authorName),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                                      child: Text('Reply', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: scheme.primary)),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    children: [
                                      DudivoReactionBar(
                                        reactions: comment.reactions,
                                        currentUserId: AppRepository.currentUserId,
                                        onReact: (emoji) {
                                          // Toggle backend reaction
                                        },
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.add_reaction_outlined, size: 18),
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                        onPressed: () {
                                          showDialog(
                                            context: context,
                                            builder: (context) => AlertDialog(
                                              contentPadding: EdgeInsets.zero,
                                              content: DudivoReactionPicker(
                                                onReact: (emoji) {
                                                  Navigator.pop(context);
                                                  // Add backend reaction
                                                },
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ],
                                  ),"""

    topic_ui = topic_ui.replace(old_row, new_row)

    with open(topic_page_path, 'w') as f:
        f.write(topic_ui)
    print("✅ Comments UI updated with Infinite Reactions.")
