import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import '../../../core/models/user_profile.dart';
import '../../../core/services/premium_access_service.dart';
import '../../../core/services/profile_customization_service.dart';

class ProfileStudioSheet extends StatefulWidget {
  final UserProfile profile;
  final String? currentImagePath;
  final Function(String?) onImageSaved;

  const ProfileStudioSheet({
    super.key,
    required this.profile,
    required this.currentImagePath,
    required this.onImageSaved,
  });

  static Future<void> show(
    BuildContext context,
    UserProfile profile,
    String? imagePath,
    Function(String?) onImageSaved,
  ) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ProfileStudioSheet(
        profile: profile,
        currentImagePath: imagePath,
        onImageSaved: onImageSaved,
      ),
    );
  }

  @override
  State<ProfileStudioSheet> createState() => _ProfileStudioSheetState();
}

class _ProfileStudioSheetState extends State<ProfileStudioSheet> {
  int _tab = 0;
  String? _previewImagePath;
  String _activeShape = 'circle';
  bool _processing = false;
  String? _previewBackdropPath;

  @override
  void initState() {
    super.initState();
    _previewImagePath = widget.currentImagePath;
  }

  Future<void> _pickImage(ImageSource source, {bool isBackdrop = false}) async {
    setState(() => _processing = true);
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        imageQuality: 88,
        maxWidth: 1400,
      );

      if (picked != null) {
        final sourceFile = File(picked.path);
        final directory = await getApplicationDocumentsDirectory();
        final avatarDir = Directory('${directory.path}/profile_images');
        if (!await avatarDir.exists()) await avatarDir.create(recursive: true);

        final filename = 'avatar_${DateTime.now().millisecondsSinceEpoch}.jpg';
        final destination = File('${avatarDir.path}/$filename');
        await sourceFile.copy(destination.path);

        setState(() {
          if (isBackdrop) {
            _previewBackdropPath = destination.path;
          } else {
            _previewImagePath = destination.path;
          }
        });
      }
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  void _handleTabChange(int index) {
    setState(() => _tab = index);
  }

  Future<void> _showPremiumLockDialog(String featureName) async {
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const Text('💎 '),
            Expanded(child: Text('Unlock $featureName')),
          ],
        ),
        content: Text(
          '$featureName is exclusive to DUDIVO Premium users. Upgrade to unlock shape customization and custom gallery backdrops!',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Get Premium'),
          ),
        ],
      ),
    );
  }

  Future<void> _saveAndClose() async {
    final premium =
        widget.profile.premium ||
        PremiumAccessService.instance.hasPremium(widget.profile.id);
    final shapeChanged =
        _activeShape != ProfileCustomizationService.avatarShape;
    final backdropChanged = _previewBackdropPath != null;

    if ((shapeChanged || backdropChanged) && !premium) {
      await _showPremiumLockDialog('Profile Studio changes');
      return;
    }

    if (shapeChanged) {
      ProfileCustomizationService.setAvatarShape(_activeShape);
    }
    if (backdropChanged) {
      ProfileCustomizationService.setBackground(_previewBackdropPath);
    }

    widget.onImageSaved(_previewImagePath);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final initial = widget.profile.displayName.trim().isEmpty
        ? 'D'
        : widget.profile.displayName.trim()[0].toUpperCase();

    return Container(
      height: MediaQuery.of(context).size.height * 0.9,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                  style: IconButton.styleFrom(
                    backgroundColor: scheme.surfaceContainerHighest,
                  ),
                ),
                Column(
                  children: [
                    const Text(
                      'Profile Studio',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: scheme.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Live Customizer',
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                FilledButton(
                  onPressed: _processing ? null : _saveAndClose,
                  style: FilledButton.styleFrom(
                    backgroundColor: scheme.primaryContainer,
                    foregroundColor: scheme.onPrimaryContainer,
                  ),
                  child: const Text(
                    'Save',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            padding: const EdgeInsets.symmetric(vertical: 24),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              children: [
                Stack(
                  alignment: Alignment.center,
                  children: [
                    if (_previewBackdropPath != null)
                      Positioned.fill(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: Image.file(
                            File(_previewBackdropPath!),
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    Container(
                      width: 180,
                      height: 180,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            scheme.primary.withValues(alpha: 0.3),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [scheme.primary, scheme.tertiary],
                        ),
                        shape: _activeShape == 'circle'
                            ? BoxShape.circle
                            : BoxShape.rectangle,
                      ),
                      child: Container(
                        width: 110,
                        height: 110,
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest,
                          shape: _activeShape == 'circle'
                              ? BoxShape.circle
                              : BoxShape.rectangle,
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: _previewImagePath != null
                            ? Image.file(
                                File(_previewImagePath!),
                                fit: BoxFit.cover,
                              )
                            : Center(
                                child: Text(
                                  initial,
                                  style: TextStyle(
                                    fontSize: 40,
                                    fontWeight: FontWeight.w900,
                                    color: scheme.primary,
                                  ),
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  widget.profile.displayName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
              ],
            ),
          ),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Row(
              children: [
                _TabBtn(
                  icon: Icons.photo_camera_outlined,
                  label: 'Photo',
                  active: _tab == 0,
                  onTap: () => _handleTabChange(0),
                ),
                _TabBtn(
                  icon: Icons.crop_free_rounded,
                  label: 'Shapes',
                  active: _tab == 1,
                  onTap: () => _handleTabChange(1),
                ),
                _TabBtn(
                  icon: Icons.military_tech_outlined,
                  label: 'Badges',
                  active: _tab == 2,
                  onTap: () => _handleTabChange(2),
                ),
                _TabBtn(
                  icon: Icons.wallpaper_rounded,
                  label: 'Backdrop',
                  active: _tab == 3,
                  onTap: () => _handleTabChange(3),
                ),
              ],
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: _tab,
              children: [
                _buildPhotoTab(scheme),
                _buildShapesTab(scheme),
                _buildBadgesTab(scheme),
                _buildBackdropTab(scheme),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoTab(ColorScheme scheme) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _ActionTile(
          icon: Icons.photo_library_rounded,
          title: 'Upload PFP from Gallery',
          subtitle: 'Free & unlimited',
          color: scheme.primary,
          onTap: () => _pickImage(ImageSource.gallery),
        ),
        const SizedBox(height: 12),
        _ActionTile(
          icon: Icons.camera_alt_rounded,
          title: 'Take Photo (Camera)',
          subtitle: 'Free & instant',
          color: scheme.tertiary,
          onTap: () => _pickImage(ImageSource.camera),
        ),
      ],
    );
  }

  Widget _buildShapesTab(ColorScheme scheme) {
    return GridView.count(
      crossAxisCount: 3,
      padding: const EdgeInsets.all(16),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      children: [
        _ShapeCard(
          name: 'Circle',
          id: 'circle',
          activeId: _activeShape,
          icon: Icons.circle_outlined,
          onTap: () => setState(() => _activeShape = 'circle'),
        ),
        _ShapeCard(
          name: 'Hexagon',
          id: 'hexagon',
          activeId: _activeShape,
          icon: Icons.hexagon_outlined,
          onTap: () => setState(() => _activeShape = 'hexagon'),
        ),
      ],
    );
  }

  Widget _buildBadgesTab(ColorScheme scheme) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: const [
        Text('Dedicated Badges', style: TextStyle(fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildBackdropTab(ColorScheme scheme) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _ActionTile(
          icon: Icons.add_photo_alternate_rounded,
          title: 'Custom Gallery Backdrop',
          subtitle: 'Requires Premium 💎',
          color: scheme.primary,
          premiumLock: !widget.profile.premium,
          onTap: () => _pickImage(ImageSource.gallery, isBackdrop: true),
        ),
      ],
    );
  }
}

class _TabBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;
  const _TabBtn({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });
  @override
  Widget build(context) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: active ? scheme.primaryContainer : Colors.transparent,
            borderRadius: BorderRadius.circular(99),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16),
              const SizedBox(width: 4),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final bool premiumLock;
  final VoidCallback onTap;
  const _ActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    this.premiumLock = false,
    required this.onTap,
  });
  @override
  Widget build(context) {
    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text(subtitle),
      onTap: onTap,
      trailing: premiumLock
          ? const Text(
              '💎 PRO',
              style: TextStyle(
                color: Colors.amber,
                fontWeight: FontWeight.bold,
              ),
            )
          : null,
    );
  }
}

class _ShapeCard extends StatelessWidget {
  final String name, id, activeId;
  final IconData icon;
  final VoidCallback onTap;
  const _ShapeCard({
    required this.name,
    required this.id,
    required this.activeId,
    required this.icon,
    required this.onTap,
  });
  @override
  Widget build(context) {
    final active = id == activeId;
    return InkWell(
      onTap: onTap,
      child: Card(
        color: active ? Colors.purple.shade900 : null,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [Icon(icon), Text(name)],
        ),
      ),
    );
  }
}
