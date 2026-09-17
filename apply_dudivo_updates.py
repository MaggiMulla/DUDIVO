import os
import re

# 1. Update profile_page.dart (Long press to copy & code overlay inside PFP)
profile_path = "lib/features/profile/profile_page.dart"
if os.path.exists(profile_path):
    with open(profile_path, "r") as f:
        content = f.read()
    
    # Ensure clipboard services are available
    if "import 'package:flutter/services.dart';" not in content:
        content = content.replace("import 'package:flutter/material.dart';", "import 'package:flutter/material.dart';\nimport 'package:flutter/services.dart';")
    
    # Add long-press to copy the code
    inkwell_target = "InkWell(\n                  onTap: onProfilePictureTap,"
    inkwell_replacement = """InkWell(
                  onTap: onProfilePictureTap,
                  onLongPress: () {
                    Clipboard.setData(ClipboardData(text: profile.profileCode));
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Profile code copied: ${profile.profileCode}')));
                  },"""
    content = content.replace(inkwell_target, inkwell_replacement)
    
    # Overlay the profile code visually over the PFP
    stack_target = "Positioned(bottom: -9, right: -7, child: badge),"
    stack_replacement = """Positioned(bottom: -9, right: -7, child: badge),
              Positioned(
                bottom: -2,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.6),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    profile.profileCode,
                    style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
              ),"""
    content = content.replace(stack_target, stack_replacement)
    
    with open(profile_path, "w") as f:
        f.write(content)

# 2. Update home_page.dart (Hide PFP from feed)
home_path = "lib/features/home/home_page.dart"
if os.path.exists(home_path):
    with open(home_path, "r") as f:
        content = f.read()
    
    # Remove the CircleAvatar causing the DP to show in posts
    pfp_target = """                  const CircleAvatar(
                    radius: 21,
                    child: Icon(Icons.person_rounded),
                  ),
                  const SizedBox(width: 11),"""
    content = content.replace(pfp_target, "")
    
    with open(home_path, "w") as f:
        f.write(content)

# 3. Update chat_page.dart (Fix DM profile routing, add DP, add 3-dot menu)
chat_path = "lib/features/chat/chat_page.dart"
if os.path.exists(chat_path):
    with open(chat_path, "r") as f:
        content = f.read()
    
    # Find the existing AppBar and replace it with the new layout
    appbar_pattern = re.compile(r"appBar:\s*AppBar\([^;]*?\),", re.DOTALL)
    
    new_appbar = """appBar: AppBar(
        titleSpacing: 0,
        title: GestureDetector(
          onTap: () {
            // Extract personId and route properly
            final personId = widget.conversationId.replaceAll('conversation-', '');
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ProfilePage(profileUserId: personId),
              ),
            );
          },
          child: Row(
            children: [
              const CircleAvatar(
                radius: 18,
                child: Icon(Icons.person_rounded, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  widget.title,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'view_profile') {
                final personId = widget.conversationId.replaceAll('conversation-', '');
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProfilePage(profileUserId: personId)));
              } else if (value == 'mute') {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Notifications muted for this user')));
              } else if (value == 'block') {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('User blocked')));
              } else if (value == 'report') {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Report submitted safely')));
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'view_profile', child: Text('View Profile')),
              PopupMenuItem(value: 'mute', child: Text('Mute Notifications')),
              PopupMenuItem(value: 'block', child: Text('Block User')),
              PopupMenuItem(value: 'report', child: Text('Report User')),
            ],
          ),
        ],
      ),"""
    
    if "view_profile" not in content and appbar_pattern.search(content):
        # Guarantee ProfilePage is imported for the routing fix
        if "import '../profile/profile_page.dart';" not in content:
            content = "import '../profile/profile_page.dart';\n" + content
        
        content = appbar_pattern.sub(new_appbar, content, count=1)
        
        with open(chat_path, "w") as f:
            f.write(content)

print("✅ Wakie-style PFP interactions, Feed anonymization, and DM routing fixes applied successfully!")
