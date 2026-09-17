import os

studio_path = 'lib/features/profile/widgets/profile_studio_sheet.dart'
if os.path.exists(studio_path):
    with open(studio_path, 'r') as f:
        code = f.read()

    # Update the preview stage gradient to use _activeBackdrop
    old_gradient = """                        gradient: RadialGradient(
                          colors: [scheme.primary.withValues(alpha: 0.3), Colors.transparent],
                        ),"""

    new_gradient = """                        gradient: RadialGradient(
                          colors: _activeBackdrop == 'sunset' 
                              ? [Colors.amber.withValues(alpha: 0.4), Colors.transparent]
                              : [scheme.primary.withValues(alpha: 0.3), Colors.transparent],
                        ),"""

    code = code.replace(old_gradient, new_gradient)

    with open(studio_path, 'w') as f:
        f.write(code)
    print("✅ Backdrop preview gradient connected to _activeBackdrop!")
