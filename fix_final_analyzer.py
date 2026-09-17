import os
import re

# 1. Clean up unused _openProfile declaration in chat_page.dart
chat_path = "lib/features/chat/chat_page.dart"
if os.path.exists(chat_path):
    with open(chat_path, "r") as f:
        content = f.read()
    
    # Remove unused private helper method if present
    content = re.sub(r"void\s+_openProfile\s*\([^\)]*\)\s*\{[^}]*\}", "", content, flags=re.DOTALL)
    
    with open(chat_path, "w") as f:
        f.write(content)

# 2. Clean up duplicate onLongPress parameters in profile_page.dart
profile_path = "lib/features/profile/profile_page.dart"
if os.path.exists(profile_path):
    with open(profile_path, "r") as f:
        content = f.read()

    # Strip out all existing onLongPress blocks to avoid duplication
    content = re.sub(r"\s*onLongPress:\s*\(\)\s*\{[^\}]*?\},", "", content, flags=re.DOTALL)
    
    # Inject a single clean onLongPress into the profile picture InkWell
    inkwell_target = "onTap: onProfilePictureTap,"
    inkwell_replacement = """onTap: onProfilePictureTap,
                  onLongPress: () {
                    Clipboard.setData(ClipboardData(text: profile.profileCode));
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Profile code copied: ${profile.profileCode}')));
                  },"""
    content = content.replace(inkwell_target, inkwell_replacement)

    with open(profile_path, "w") as f:
        f.write(content)

print("✅ Final analyzer clean up completed!")
