import os

studio_path = 'lib/features/profile/widgets/profile_studio_sheet.dart'
if os.path.exists(studio_path):
    with open(studio_path, 'r') as f:
        code = f.read()

    # Change final bool _processing to mutable bool _processing
    code = code.replace("final bool _processing", "bool _processing")
    code = code.replace("const bool _processing", "bool _processing")

    with open(studio_path, 'w') as f:
        f.write(code)
    print("✅ _processing made mutable!")
