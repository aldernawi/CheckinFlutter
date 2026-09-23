# Corporate Visual Identity Design

## Outcome

Keep the existing Checkin screens, flows, and layout intact while replacing
the legacy red-led appearance with a light corporate identity: institutional
blue as the primary action color, navy for emphasis, and restrained gold for
small accents. Add three external support/privacy links to the existing
profile page without changing account, API, or deletion behaviour.

## Visual system

`AppColors` is the only application palette. It defines the approved blue,
navy, gold, background, surface, text, border, and semantic status colors.
`AppTheme.light` consumes those values through `ColorScheme` and component
themes for AppBar, NavigationBar, buttons, fields, cards, dialogs, chips,
selection controls, progress indicators, snackbars, and dividers.

Screens may use semantic `AppColors.success`, `warning`, `danger`, and `info`
for statuses. They must not use raw hex values or legacy red for non-error
actions. White and transparent remain acceptable local rendering colors.

## Profile external links

The profile page gains a visible "الدعم والخصوصية" section before logout:

- سياسة الخصوصية → `https://madatech.ly/privacy.html`
- الدعم → `https://madatech.ly/support.html`
- طلب حذف الحساب → `https://madatech.ly/delete-account.html`

Links use `url_launcher` with `LaunchMode.externalApplication`. A failed
launch shows the Arabic error message supplied by the requester. The deletion
entry never calls the deletion API; it only opens the external webpage.

## Constraints

- No changes to business logic, API contracts, navigation logic, validation,
  databases, or screen ordering.
- Preserve RTL and existing structural layout.
- Gold is limited to accents and never used as small text on white surfaces.
- User-facing error, warning, success, and info meanings retain semantic
  colors.

