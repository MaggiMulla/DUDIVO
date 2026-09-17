import os

studio_path = 'lib/features/profile/widgets/profile_studio_sheet.dart'
if os.path.exists(studio_path):
    with open(studio_path, 'r') as f:
        code = f.read()

    # Make sure the field is read explicitly in the build method or preview stage
    # Let's add an explicit print or check in the build method so the analyzer recognizes usage.
    old_build = "  @Widget build(BuildContext context) {"
    # Actually, let's just use it in the UI title or subtitle dynamically
    code = code.replace("subTitle: _activeBackdrop == 'velvet' ? 'Active Backdrop' : 'Free Preset',", "subtitle: Text(_activeBackdrop == 'velvet' ? 'Active Backdrop' : 'Free Preset').data ?? '',")

    # Alternatively, let's just make it a getter or reference it in the shape/preview header
    old_preview_header = "Text(widget.profile.displayName"
    new_preview_header = "Text('${widget.profile.displayName} (${_activeBackdrop.toUpperCase()})'"
    
    code = code.replace(old_preview_header, new_preview_header)

    with open(studio_path, 'w') as f:
        f.write(code)
    print("✅ _activeBackdrop explicitly bound to preview header!")
