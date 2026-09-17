import os

home_path = "lib/features/home/home_page.dart"
if os.path.exists(home_path):
    with open(home_path, "r") as f:
        lines = f.readlines()

    new_lines = []
    for line in lines:
        if "'../community/widgets/author_identity.dart'" in line or "'../../core/widgets/reaction_components.dart'" in line:
            continue
        new_lines.append(line)

    with open(home_path, "w") as f:
        f.writelines(new_lines)
    print("✅ Unused imports cleanly removed!")

