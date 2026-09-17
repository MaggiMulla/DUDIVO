import os
import re

profile_path = "lib/features/profile/profile_page.dart"
if os.path.exists(profile_path):
    with open(profile_path, "r") as f:
        code = f.read()

    # Completely remove all occurrences of onLongPress with any block contents
    code = re.sub(r"\s*onLongPress:\s*\(\)\s*\{[^}]*?\},?", "", code, flags=re.DOTALL)

    # Insert exactly one clean onLongPress right after onTap: onProfilePictureTap,
    target = "onTap: onProfilePictureTap,"
    replacement = """onTap: onProfilePictureTap,
                  onLongPress: () {
                    Clipboard.setData(ClipboardData(text: profile.profileCode));
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Profile code copied: ${profile.profileCode}')));
                  },"""

    if target in code and "onLongPress:" not in code:
        code = code.replace(target, replacement, 1)

    with open(profile_path, "w") as f:
        f.write(code)
    print("✅ Successfully purged duplicate onLongPress parameters and re-inserted a single clean one.")
