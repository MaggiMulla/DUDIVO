import os
import re

repo_path = 'lib/core/data/app_repository.dart'
if os.path.exists(repo_path):
    with open(repo_path, 'r') as f:
        content = f.read()

    # Find all instances of the new method
    pattern = r'\s*Map<String, List<String>> getTopicReactions\(String topicId\) \{.*?return map;\n\s*\}'
    matches = list(re.finditer(pattern, content, flags=re.DOTALL))

    if len(matches) > 1:
        # Remove all extra copies, keeping only the first one
        for match in reversed(matches[1:]):
            content = content[:match.start()] + content[match.end():]
        
        with open(repo_path, 'w') as f:
            f.write(content)
        print("✅ Fixed duplicate getTopicReactions method in app_repository.dart!")
    else:
        print("No duplicates found.")
