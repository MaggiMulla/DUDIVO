import os

studio_path = 'lib/features/profile/widgets/profile_studio_sheet.dart'
if os.path.exists(studio_path):
    with open(studio_path, 'r') as f:
        code = f.read()

    # Update _buildBackdropTab to use and update _activeBackdrop
    old_backdrop_tab = """  Widget _buildBackdropTab(ColorScheme scheme) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _ActionTile(icon: Icons.add_photo_alternate_rounded, title: 'Custom Gallery Backdrop', subtitle: 'Requires Premium 💎', color: scheme.primary, premiumLock: !widget.profile.premium, onTap: () => _pickImage(ImageSource.gallery, isBackdrop: true)),
      ],
    );
  }"""

    new_backdrop_tab = """  Widget _buildBackdropTab(ColorScheme scheme) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _ActionTile(
          icon: Icons.wallpaper_rounded,
          title: 'Midnight Velvet',
          subtitle: _activeBackdrop == 'velvet' ? 'Active Backdrop' : 'Free Preset',
          color: scheme.primary,
          onTap: () => setState(() => _activeBackdrop = 'velvet'),
        ),
        const SizedBox(height: 12),
        _ActionTile(
          icon: Icons.wb_sunny_rounded,
          title: 'Sunset Horizon',
          subtitle: _activeBackdrop == 'sunset' ? 'Active Backdrop' : 'Free Preset',
          color: Colors.amber,
          onTap: () => setState(() => _activeBackdrop = 'sunset'),
        ),
        const SizedBox(height: 12),
        _ActionTile(
          icon: Icons.add_photo_alternate_rounded,
          title: 'Custom Gallery Backdrop',
          subtitle: 'Requires Premium 💎',
          color: scheme.tertiary,
          premiumLock: !widget.profile.premium,
          onTap: () => _pickImage(ImageSource.gallery, isBackdrop: true),
        ),
      ],
    );
  }"""

    code = code.replace(old_backdrop_tab, new_backdrop_tab)

    with open(studio_path, 'w') as f:
        f.write(code)
    print("✅ _activeBackdrop fully integrated into Backdrop tab!")
