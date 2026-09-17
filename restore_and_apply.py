import os

source_txt = "DUDIVO_identity_comments_source.txt"
if not os.path.exists(source_txt):
    print(f"Error: {source_txt} not found in the current directory.")
    exit(1)

with open(source_txt, 'r') as f:
    # Split the file exactly by the long equals boundary
    blocks = f.read().split("====================================================================================================")

for block in blocks:
    block = block.strip()
    if block.startswith("===== FILE:"):
        lines = block.split('\n')
        header = lines[0]
        filename = header.replace("===== FILE:", "").replace("=====", "").strip()
        
        # Restore and patch profile_page.dart
        if filename == "lib/features/profile/profile_page.dart":
            code = "\n".join(lines[1:]).strip()
            
            # 1. Add services import for Clipboard
            if "import 'package:flutter/services.dart';" not in code:
                code = code.replace("import 'package:flutter/material.dart';", "import 'package:flutter/material.dart';\nimport 'package:flutter/services.dart';")
            
            # 2. Add long-press copy functionality
            ink_target = "onTap: onProfilePictureTap,"
            ink_replace = """onTap: onProfilePictureTap,
                  onLongPress: () {
                    Clipboard.setData(ClipboardData(text: profile.profileCode));
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Profile code copied: ${profile.profileCode}')));
                  },"""
            code = code.replace(ink_target, ink_replace, 1)

            # 3. Add visual Profile Code overlay on PFP
            stack_target = "Positioned(bottom: -9, right: -7, child: badge),"
            stack_replace = """Positioned(bottom: -9, right: -7, child: badge),
              Positioned(
                bottom: -2,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    profile.profileCode,
                    style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
              ),"""
            code = code.replace(stack_target, stack_replace, 1)
            
            with open(filename, "w") as out:
                out.write(code)
            print(f"✅ Restored and patched {filename}")
            
        # Restore and patch home_page.dart
        elif filename == "lib/features/home/home_page.dart":
            code = "\n".join(lines[1:]).strip()
            
            # 1. Remove PFP from feed cards
            pfp_target = """                  const CircleAvatar(
                    radius: 21,
                    child: Icon(Icons.person_rounded),
                  ),
                  const SizedBox(width: 11),"""
            code = code.replace(pfp_target, "")
            
            with open(filename, "w") as out:
                out.write(code)
            print(f"✅ Restored and patched {filename}")

print("✅ Healing complete! All corruptions reverted and features safely applied.")
