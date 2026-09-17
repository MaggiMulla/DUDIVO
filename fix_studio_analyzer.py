import os

studio_path = 'lib/features/profile/widgets/profile_studio_sheet.dart'
if os.path.exists(studio_path):
    with open(studio_path, 'r') as f:
        code = f.read()

    # Clean up unused or non-final field warnings
    code = code.replace("String _activeBackdrop = 'velvet';", "final String _activeBackdrop = 'velvet';")
    
    with open(studio_path, 'w') as f:
        f.write(code)
    print("✅ Studio analyzer warnings fixed!")
