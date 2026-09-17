import os

home_path = "lib/features/home/home_page.dart"
if os.path.exists(home_path):
    with open(home_path, "r") as f:
        lines = f.read().split('\n')

    # Check if we already injected the routing logic
    if not any("ProfilePage(profileUserId: topic.creatorId)" in l for l in lines):
        insert_idx = -1
        indent = ""
        
        # 1. Find the exact line rendering the creator's name
        for i, line in enumerate(lines):
            if 'repository.getUserName(topic.creatorId)' in line:
                # 2. Backtrack up to the 'Expanded(' widget wrapping it
                for j in range(i, max(0, i-15), -1):
                    if 'Expanded(' in lines[j]:
                        insert_idx = j
                        # Capture the exact indentation for formatting
                        indent = lines[j][:len(lines[j]) - len(lines[j].lstrip())]
                        break
                break
        
        if insert_idx != -1:
            # 3. Inject the clickable Profile Picture
            widget_code = f"""{indent}GestureDetector(
{indent}  onTap: () {{
{indent}    Navigator.of(context).push(
{indent}      MaterialPageRoute(
{indent}        builder: (_) => ProfilePage(profileUserId: topic.creatorId),
{indent}      ),
{indent}    );
{indent}  }},
{indent}  child: const CircleAvatar(
{indent}    radius: 21,
{indent}    child: Icon(Icons.person_rounded),
{indent}  ),
{indent}),
{indent}const SizedBox(width: 11),"""
            
            lines.insert(insert_idx, widget_code)
            
            # 4. Ensure the import is present
            import_stmt = "import '../profile/profile_page.dart';"
            if not any(import_stmt in l for l in lines):
                lines.insert(0, import_stmt)
                
            with open(home_path, "w") as f:
                f.write('\n'.join(lines))
            print("✅ Successfully restored the clickable PFP to the feed!")
        else:
            print("❌ Could not find target line in _FeedPostCard.")
    else:
        print("✅ PFP is already injected!")

