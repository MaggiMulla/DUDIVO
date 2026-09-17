import os
import re

home_path = "lib/features/home/home_page.dart"
if os.path.exists(home_path):
    with open(home_path, "r") as f:
        code = f.read()

    # 1. Ensure the import is present (just in case it got deleted)
    if "import '../profile/profile_page.dart';" not in code:
        code = "import '../profile/profile_page.dart';\n" + code

    # 2. A bulletproof regex that ignores all whitespace/newlines
    pattern = re.compile(
        r"Row\(\s*children:\s*\[\s*"
        r"(?:const\s+CircleAvatar\(\s*radius:\s*21,\s*child:\s*Icon\(Icons\.person_rounded\),\s*\),\s*const\s+SizedBox\(width:\s*11\),\s*)?"
        r"Expanded\(\s*child:\s*Column\(\s*crossAxisAlignment:\s*CrossAxisAlignment\.start,\s*children:\s*\[\s*Text\(\s*repository\.getUserName\(topic\.creatorId\)",
        re.DOTALL
    )

    # 3. The new clickable PFP block
    replacement = """Row(
                children: [
                  GestureDetector(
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
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          repository.getUserName(topic.creatorId)"""

    # Apply the fix if it isn't already there
    if "ProfilePage(profileUserId: topic.creatorId)" not in code:
        code = pattern.sub(replacement, code, count=1)

    with open(home_path, "w") as f:
        f.write(code)
    print("✅ PFP restored, wired up, and import consumed!")

