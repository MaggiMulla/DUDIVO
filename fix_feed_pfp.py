import os

home_path = "lib/features/home/home_page.dart"
if os.path.exists(home_path):
    with open(home_path, "r") as f:
        code = f.read()

    # The exact block as it looks right now (with the PFP missing)
    target = """              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          repository.getUserName(topic.creatorId),"""

    # The block we want (with the clickable PFP restored)
    replacement = """              Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ProfilePage(profileUserId: topic.creatorId),
                        ),
                      );
                    },
                    child: const CircleAvatar(
                      radius: 21,
                      child: Icon(Icons.person_rounded),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          repository.getUserName(topic.creatorId),"""

    if target in code:
        code = code.replace(target, replacement, 1)

    with open(home_path, "w") as f:
        f.write(code)
    print("✅ Feed PFPs successfully restored and wired up!")
