import os

bar_path = 'lib/core/widgets/dudivo_reaction_bar.dart'
picker_path = 'lib/core/widgets/dudivo_reaction_picker.dart'

# 1. Remove unused import in DudivoReactionBar
with open(bar_path, 'r') as f:
    bar_code = f.read()

bar_code = bar_code.replace("import 'dudivo_reaction_picker.dart';\n", "")

with open(bar_path, 'w') as f:
    f.write(bar_code)

# 2. Update deprecated withOpacity to withValues in DudivoReactionPicker
with open(picker_path, 'r') as f:
    picker_code = f.read()

picker_code = picker_code.replace(".withOpacity(", ".withValues(alpha: ")

with open(picker_path, 'w') as f:
    f.write(picker_code)

print("✅ Analyzer warnings fixed!")
