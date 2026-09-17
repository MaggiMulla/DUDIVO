import os

studio_path = 'lib/features/profile/widgets/profile_studio_sheet.dart'
if os.path.exists(studio_path):
    with open(studio_path, 'r') as f:
        code = f.read()

    # Restrict shape tab (index 1) to Premium users
    old_tab_logic = """  void _handleTabChange(int index) {
    // Shapes, badges, and standard backdrops are now free for all users.
    setState(() => _tab = index);
  }"""

    new_tab_logic = """  void _handleTabChange(int index) {
    // Shape changes (index 1) and custom gallery backdrops require Premium.
    if (index == 1 && !widget.profile.premium) {
      _showPremiumLockDialog('Shape Customization');
      return;
    }
    setState(() => _tab = index);
  }"""

    code = code.replace(old_tab_logic, new_tab_logic)

    with open(studio_path, 'w') as f:
        f.write(code)
    print("✅ Shape customization successfully locked to Premium!")

