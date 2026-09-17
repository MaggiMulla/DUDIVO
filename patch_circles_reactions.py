import re
import os

room_path = 'lib/features/rooms/voice_room_page.dart'

if os.path.exists(room_path):
    with open(room_path, 'r') as f:
        room_ui = f.read()

    # 1. Add the necessary imports
    if 'dudivo_reaction_bar.dart' not in room_ui:
        room_ui = room_ui.replace(
            "import 'package:flutter/material.dart';", 
            "import 'package:flutter/material.dart';\nimport '../../core/widgets/dudivo_reaction_picker.dart';\nimport '../../core/widgets/dudivo_reaction_bar.dart';"
        )

    # 2. Replace the old DudivoReactionPills and picker inside the Circle Chat Message
    room_ui = re.sub(
        r'if\s*\(message\.reactions\.isNotEmpty\)\s*DudivoReactionPills\(.*?icon:\s*const\s*Icon\(Icons\.add_reaction_outlined\),\s*\),\s*\),',
        r'''Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: DudivoReactionBar(
                          reactions: message.reactions,
                          currentUserId: AppRepository.currentUserId,
                          onReact: onReaction,
                        ),
                      ),
                      IconButton(
                        tooltip: 'React',
                        iconSize: 20,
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
                                  onReaction(emoji);
                                },
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.add_reaction_outlined),
                      ),
                    ],
                  ),''',
        room_ui,
        flags=re.DOTALL
    )

    # 3. Replace the limited PopupMenuButton in _BottomControls (Room Reactions)
    room_ui = re.sub(
        r'PopupMenuButton<String>\(\s*tooltip:\s*\'React\',.*?child:\s*const\s*Padding\(\s*padding:\s*EdgeInsets\.all\(10\),\s*child:\s*Icon\(Icons\.emoji_emotions_rounded\),\s*\),\s*\),',
        r'''IconButton(
                tooltip: 'React',
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (context) => AlertDialog(
                      contentPadding: EdgeInsets.zero,
                      content: DudivoReactionPicker(
                        onReact: (emoji) {
                          Navigator.pop(context);
                          onReaction(emoji);
                        },
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.emoji_emotions_rounded),
              ),''',
        room_ui,
        flags=re.DOTALL
    )

    with open(room_path, 'w') as f:
        f.write(room_ui)
    print("✅ Circles UI updated with Infinite Reactions & Top 4 limit!")
else:
    print("❌ Could not find voice_room_page.dart.")
