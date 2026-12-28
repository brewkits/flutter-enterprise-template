# Shared UI Components

Reusable widgets are implemented in `packages/flutter_base_ui/lib/components/`. The source and public exports are authoritative; this page gives a navigation guide rather than duplicating every constructor.

## Component areas

- Buttons, badges, chips, and tabs
- App bars, bottom navigation, and search
- Dialogs, bottom sheets, loading, empty, and error states
- Form fields, dropdowns, and helper text
- File attachments, avatars, and image loading
- Toasts and layout or widget extensions

Browse the `components/` directory and its barrel exports to find the current API. Check the component's tests for supported states, semantics, and interaction behavior.

## Usage guidance

- Prefer shared components when they meet the feature's requirements.
- Use theme and design tokens instead of hard-coded colors or spacing.
- Preserve accessibility labels, focus behavior, and keyboard support.
- Keep feature-specific composition in the feature package.
- Do not import private implementation files when a public barrel export exists.
- Add widget tests for behavior and golden tests when visual output is a stable contract.

## Adding or changing a component

1. Confirm the component is genuinely reusable across features.
2. Add or update the public API and theme integration.
3. Cover loading, disabled, error, and accessibility states where relevant.
4. Update examples or documentation when the public API changes.
