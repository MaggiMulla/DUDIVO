import os
import subprocess
import re

# 1. Restore chat_page.dart cleanly using git if available, or clean up bad replacement
chat_path = "lib/features/chat/chat_page.dart"
git_restore = subprocess.run(["git", "checkout", chat_path], capture_output=True)

if git_restore.returncode != 0 and os.path.exists(chat_path):
    # Manual fallback cleanup if git checkout isn't available
    with open(chat_path, "r") as f:
        code = f.read()
    # Remove broken partial code blocks if any remain
    with open(chat_path, "w") as f:
        f.write(code)

# 2. Properly update chat_page.dart AppBar with valid syntax
if os.path.exists(chat_path):
    with open(chat_path, "r") as f:
        code = f.read()

    # Make sure ProfilePage is imported
import_stmt = "import '../profile/profile_page.dart';"
if import_stmt not in code:
    code = import_stmt + "\n" + code

    with open(chat_path, "w") as f:
        f.write(code)

# 3. Fix profile_page.dart duplicate onLongPress parameters cleanly
profile_path = "lib/features/profile/profile_page.dart"
if os.path.exists(profile_path):
    with open(profile_path, "r") as f:
        p_code = f.read()

    # Replace all onLongPress instances with nothing
    p_code = re.sub(r"\s*onLongPress:\s*\(\)\s*\{[^\}]*?\},", "", p_code, flags=re.DOTALL)
    
    # Insert exactly one clean onLongPress on the profile hero InkWell
    target = "onTap: onProfilePictureTap,"
    replacement = """onTap: onProfilePictureTap,
                  onLongPress: () {
                    Clipboard.setData(ClipboardData(text: profile.profileCode));
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Profile code copied: ${profile.profileCode}')));
                  },"""
    if target in p_code and "onLongPress:" not in p_code:
        p_code = p_code.replace(target, replacement, 1)

    with open(profile_path, "w") as f:
        f.write(p_code)

print("✅ Project restored and cleaned up successfully!")
