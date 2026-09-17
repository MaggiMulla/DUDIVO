import os
import re

home_path = "lib/features/home/home_page.dart"
if os.path.exists(home_path):
    with open(home_path, "r") as f:
        code = f.read()

    # 1. Clean out any existing (non-clickable) CircleAvatar in this specific spot
    old_pfp_regex = r"const\s+CircleAvatar\(\s*radius:\s*21,\s*child:\s*Icon\(Icons\.person_rounded\),\s*\),\s*const\s+SizedBox\(width:\s*11\),\s*"
    code = re.sub(old_pfp_regex, "", code)

    # 2. Inject the new clickable PFP right before the Expanded widget containing the creator's name
    target_regex = r"(Expanded\(\s*child:\s*Column\(\s*crossAxisAlignment:\s*CrossAxisAlignment\.start,\s*children:\s*\[\s*Text\(\s*repository\.getUserName\(topic\.creatorId\),)"
    
    replacement = r"""GestureDetector(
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
                  \1"""

    # Ensure we don't accidentally duplicate it
    if "ProfilePage(profileUserId: topic.creatorId)" not in code:
        code = re.sub(target_regex, replacement, code, count=1)

    with open(home_path, "w") as f:
        f.write(code)
    print("✅ Feed PFPs successfully restored and wired up!")

