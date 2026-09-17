import os

studio_path = 'lib/features/profile/widgets/profile_studio_sheet.dart'
if os.path.exists(studio_path):
    with open(studio_path, 'r') as f:
        code = f.read()

    # Use _activeBackdrop directly to dynamically change the avatar border color in the live stage
    old_border = "gradient: LinearGradient(colors: [scheme.primary, scheme.tertiary]),"
    new_border = "gradient: LinearGradient(colors: _activeBackdrop == 'sunset' ? [Colors.amber, Colors.deepOrange] : [scheme.primary, scheme.tertiary]),"

    code = code.replace(old_border, new_border)

    with open(studio_path, 'w') as f:
        f.write(code)
    print("✅ _activeBackdrop used in avatar border gradient!")
