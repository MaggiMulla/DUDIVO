# DUDIVO - Developer Agent System Guidelines

## 1. Project Context & Environment
* **Project Name:** DUDIVO
* **Framework:** Flutter (Android Native Execution Target)
* **Working Directory:** `~/dudivo_app` inside Termux on Android (aarch64)
* **Code Injection Constraints:** The user operates strictly in a headless Termux shell environment without a heavy desktop IDE. All file modifications, structural expansions, and layout adjustments are handled natively via automated Python search-and-replace patch scripts or terminal execution tools.

## 2. Core UI/UX & Theme Guidelines
* **Design Language:** Adhere strictly to Material Design 3 guidelines.
* **Component Paradigms:** Prioritize clean, modern components featuring explicit sizing tokens, proportional padding mappings, and modular custom widgets. 
* **Layout Layout Integration:** Ensure all newly generated UI components align seamlessly with structural code trees, style attributes, and widget definitions parsed out of Google Stitch workspace layouts.
* **Theme Enforcement:** Do not hardcode raw colors or margins inline. Always access style tokens globally or wrap definitions in custom themes to keep layouts decoupled from components.

## 3. Formatting & Output Rules
* **Code Completeness:** Never truncate code output, omit segments with comments like `// ... rest of code`, or skip layout boilerplate. Provide fully formed, valid Dart code blocks that can be read cleanly by text parsing utilities.
* **Architectural Boundaries:** Strictly maintain project separation of layers (e.g., UI Views, Controllers/State Management, Core Data/Models). Never mix state initialization logic directly inside presentation rendering blocks.
* **Python-Friendly Generation:** When asked to create structural patches, format changes as clean blocks with clear anchoring comments or hooks so that Python line-replacement scripts can easily execute changes without throwing syntax errors.
