import os
import re

home_path = "lib/features/home/home_page.dart"
if os.path.exists(home_path):
    with open(home_path, "r") as f:
        code = f.read()

    # 1. Ensure ProfilePage is imported for the routing
    import_stmt = "import '../profile/profile_page.dart';"
    if import_stmt not in code:
        # Try injecting cleanly near another internal import
        if "import '../chat/chat_page.dart';" in code:
            code = code.replace("import '../chat/chat_page.dart';", "import '../chat/chat_page.dart';\n" + import_stmt)
        else:
            code = import_stmt + "\n" + code

    # 2. Pattern to find the exact layout Row inside _FeedPostCard
    target_pattern = r"(Row\(\s*children:\s*\[\s*)(Expanded\(\s*child:\s*Column\(\s*crossAxisAlignment:\s*CrossAxisAlignment\.start,\s*children:\s*\[\s*Text\(\s*repository\.getUserName\(topic\.creatorId\),)"
    
    # 3. Inject the clickable PFP back into the tree
    replacement = r"""\1GestureDetector(
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ProfilePage(profileUserId: topic.creatorId),
                        ),
                      );
                    },
                    child: const CircleAvatar(
                      radius: 21,
                      child: Icon(Icons.person_rounded),
                    ),
                  ),
                  const SizedBox(width: 11),
                  \2"""
    
    # Only apply if it hasn't been applied yet
    if "ProfilePage(profileUserId: topic.creatorId)" not in code:
        code = re.sub(target_pattern, replacement, code, count=1)

    with open(home_path, "w") as f:
        f.write(code)
    print("✅ Feed PFPs restored and made clickable!")

