path = 'lib/features/community/widgets/author_identity.dart'
with open(path, 'r') as f:
    code = f.read()

code = code.replace("errorBuilder: (_, __, ___)", "errorBuilder: (_, _, _)")

with open(path, 'w') as f:
    f.write(code)

print("Fixed unnecessary underscores!")
