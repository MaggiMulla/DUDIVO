import os

topic_path = 'lib/features/community/community_topic_page.dart'
if os.path.exists(topic_path):
    with open(topic_path, 'r') as f:
        topic_code = f.read()
    
    topic_code = topic_code.replace("import '../../core/widgets/dudivo_reaction_picker.dart';\n", "")
    topic_code = topic_code.replace("import '../../core/widgets/dudivo_reaction_bar.dart';\n", "")
    
    with open(topic_path, 'w') as f:
        f.write(topic_code)

room_path = 'lib/features/rooms/voice_room_page.dart'
if os.path.exists(room_path):
    with open(room_path, 'r') as f:
        room_code = f.read()
    
    room_code = room_code.replace("import '../../core/widgets/reaction_components.dart';\n", "")
    
    with open(room_path, 'w') as f:
        f.write(room_code)

print("✅ Unused imports scrubbed!")
