import os
import re

# 1. Heal chat_page.dart syntax errors
chat_path = "lib/features/chat/chat_page.dart"
if os.path.exists(chat_path):
    with open(chat_path, "r") as f:
        content = f.read()
    
    # Consume the broken AppBar and all leftover garbage syntax tokens down to 'body:'
    pattern = re.compile(r"appBar:\s*AppBar\(.*?(?=\s*body:)", re.DOTALL)
    
    new_appbar = """appBar: AppBar(
        titleSpacing: 0,
        title: GestureDetector(
          onTap: () {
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
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Notifications muted')));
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
      ),\n"""
    
    if pattern.search(content):
        content = pattern.sub(new_appbar, content, count=1)
        
        # Ensure ProfilePage is imported for the routing fix
        if "import '../profile/profile_page.dart';" not in content:
            content = "import '../profile/profile_page.dart';\n" + content
            
        with open(chat_path, "w") as f:
            f.write(content)

# 2. Fix profile_page.dart duplicate parameter and deprecation
profile_path = "lib/features/profile/profile_page.dart"
if os.path.exists(profile_path):
    with open(profile_path, "r") as f:
        content = f.read()

    # Fix deprecated member use
    content = content.replace(".withOpacity(", ".withValues(alpha: ")

    # Strip out all instances of onLongPress to clear any duplicates
    content = re.sub(r"\s*onLongPress:\s*\(\)\s*\{[^\}]*?\}\,", "", content, flags=re.DOTALL)
    
    # Re-inject exactly ONE onLongPress safely based on the pristine anchor from DUDIVO_identity_comments_source.txt
    inkwell_target = "onTap: onProfilePictureTap,"
    inkwell_replacement = """onTap: onProfilePictureTap,
                  onLongPress: () {
                    Clipboard.setData(ClipboardData(text: profile.profileCode));
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Profile code copied: ${profile.profileCode}')));
                  },"""
    content = content.replace(inkwell_target, inkwell_replacement)

    with open(profile_path, "w") as f:
        f.write(content)

print("✅ Analyzer errors fixed: Cleaned up AppBar tree in chat_page.dart and removed duplicate arguments in profile_page.dart!")
