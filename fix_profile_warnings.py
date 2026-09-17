import os
import re

profile_path = 'lib/features/profile/profile_page.dart'
if os.path.exists(profile_path):
    with open(profile_path, 'r') as f:
        code = f.read()

    # 1. Remove the unused 'trailing' parameter from _ModernProfileSection
    code = re.sub(r'\s*final Widget\? trailing;', '', code)
    code = re.sub(r'\s*this\.trailing,?', '', code)
    code = re.sub(r'\s*if\s*\(trailing\s*!=\s*null\)\s*trailing!,?', '', code)

    # 2. Smartly remove the dead _ModernBadgePill class
    def remove_class(source, class_name):
        start_idx = source.find(f'class {class_name}')
        if start_idx == -1: return source
        brace_start = source.find('{', start_idx)
        if brace_start == -1: return source
        brace_count = 1
        idx = brace_start + 1
        while brace_count > 0 and idx < len(source):
            if source[idx] == '{': brace_count += 1
            elif source[idx] == '}': brace_count -= 1
            idx += 1
        return source[:start_idx] + source[idx:]

    code = remove_class(code, '_ModernBadgePill')

    with open(profile_path, 'w') as f:
        f.write(code)
    
    print("✅ Fixed unused parameter and dead class warnings!")
