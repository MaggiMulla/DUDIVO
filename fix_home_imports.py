import re

path = 'lib/features/home/home_page.dart'
with open(path, 'r') as f:
    code = f.read()

# 1. Strip the unused dart:io import
code = re.sub(r"import\s+'dart:io';\n?", "", code)

# 2. Prepare missing imports
imports_to_add = []
if "author_identity.dart" not in code:
    imports_to_add.append("import '../community/widgets/author_identity.dart';")
if "reaction_components.dart" not in code:
    imports_to_add.append("import '../../core/widgets/reaction_components.dart';")

# 3. Inject missing imports safely below the flutter/material.dart import
if imports_to_add:
    replacement = "import 'package:flutter/material.dart';\n" + "\n".join(imports_to_add)
    code = code.replace("import 'package:flutter/material.dart';", replacement, 1)

with open(path, 'w') as f:
    f.write(code)

print("Fixed imports in home_page.dart")
