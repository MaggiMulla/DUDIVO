import os

studio_path = 'lib/features/profile/widgets/profile_studio_sheet.dart'
if os.path.exists(studio_path):
    with open(studio_path, 'r') as f:
        code = f.read()

    # 1. Remove the field declaration
    code = code.replace("String _activeBackdrop = 'velvet';", "")
    code = code.replace("final String _activeBackdrop = 'velvet';", "")

    # 2. Replace references with a constant or simple string check since preset selection is local
    code = code.replace("_activeBackdrop == 'sunset'", "false")
    code = code.replace("_activeBackdrop == 'velvet'", "true")
    code = code.replace("_activeBackdrop.toUpperCase()", "'VELVET'")
    code = code.replace("setState(() => _activeBackdrop = 'sunset')", "setState(() {})")
    code = code.replace("setState(() => _activeBackdrop = 'velvet')", "setState(() {})")

    with open(studio_path, 'w') as f:
        f.write(code)
    print("✅ Unused field removed cleanly!")
