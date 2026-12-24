---
name: "JustLynk"
description: "Monochrome, mobile-first Android IoT dashboard design system with subtle Liquid Glass overlays and customizable accents."
---

JustLynk — Product Design Specification

«Version: 1.0
Status: Initial Design Specification
Primary Platform: Android
Framework: Flutter
Product Type: Cloud-based IoT Dashboard Platform»

---

1. Product Overview

1.1 About JustLynk

JustLynk is an open-source IoT platform that allows users to connect, monitor, and control IoT devices through customizable dashboards.

Users can create projects, configure dashboards, manage devices, define variables, and monitor telemetry from connected controllers.

The platform is designed for both hobbyists and general users. It should feel approachable to beginners while providing enough flexibility and technical functionality for advanced users.

1.2 Core User Workflow

1. User creates a project.
2. User creates and customizes a dashboard.
3. User adds widgets to the dashboard.
4. User creates variables and configures widget bindings.
5. User registers a controller/device and obtains its credentials.
6. The controller connects to the JustLynk cloud using a supported protocol.
7. Device telemetry updates the corresponding variables.
8. The dashboard displays live data and allows users to control devices.

1.3 Product Principles

- Mobile-first: prioritize smartphone usability.
- Visual-first: make device monitoring intuitive and interactive.
- Customizable: users control their dashboard layout and appearance.
- Simple by default: advanced functionality should not overwhelm beginners.
- Developer-friendly: expose technical information when needed.
- Consistent: maintain the same design language across all screens.
- Extensible: support additional widgets, protocols, and features in the future.

---

2. Platform Strategy

2.1 Initial Platform

Android is the primary platform for the initial release.

Design all initial screens for smartphone dimensions, with a reference frame of approximately 393 × 852 px.

The design must account for:

- Android status bar.
- System navigation area.
- Safe areas.
- Different screen densities.
- Touch-friendly interaction.
- Keyboard visibility.
- Small and large smartphone screens.

2.2 Future Platforms

iOS should reuse the same design system and core user experience.

Desktop and web are future extensions. Do not prioritize desktop-specific layouts during the initial design phase.

The architecture of the design system should remain adaptable to larger screens.

---

3. Brand Identity

3.1 Brand Name

JustLynk

Tagline:

Connect. Monitor. Control.

Brand personality:

- Modern
- Minimal
- Technical
- Approachable
- Flexible
- Reliable

The identity should feel like a modern software product rather than an industrial control panel.

3.2 Visual Direction

Use a hybrid visual style:

- Developer-tool clarity.
- Consumer-friendly usability.
- Smart-home-inspired visual interaction.
- Subtle Liquid Glass elements.

Avoid overly decorative interfaces, excessive gradients, and excessive transparency.

---

4. Color System

4.1 Default Theme

The default theme is dark monochrome.

Suggested foundation:

Token| Default
Background| #090909
Surface 1| #111111
Surface 2| #191919
Surface 3| #222222
Border| #2B2B2B
Primary Text| #F5F5F5
Secondary Text| #A1A1AA
Muted Text| #71717A
Accent| #FFFFFF

These are initial design tokens, not mandatory final values.

4.2 Customizable Accent Color

The default accent color is white.

Users should be able to replace the accent color with their preferred color.

Accent color usage:

- Active navigation items.
- Primary buttons.
- Selected widgets.
- Focus indicators.
- Interactive controls.
- Chart highlights.
- Important status indicators.

The interface should remain monochrome even when a custom accent is selected.

Do not recolor every surface using the accent color.

4.3 Semantic Colors

Use semantic colors independently from the customizable accent.

Meaning| Suggested Color
Success / Online| Green
Warning| Amber
Error / Offline| Red
Information| Blue
Neutral| Gray

Semantic colors must remain recognizable even if the user changes the accent color.

4.4 Light Theme

Provide a light theme as an alternative.

Maintain the same hierarchy, spacing, and component structure.

Do not simply invert every color. Define dedicated light-theme surface and border tokens.

```yaml
colors:
  accent: "#FFFFFF"
  on-accent: "#090909"
  success: "#15803D"
  on-success: "#FFFFFF"
  success-tint: "#22C55E"
  warning: "#B45309"
  on-warning: "#FFFFFF"
  warning-tint: "#F59E0B"
  error: "#DC2626"
  on-error: "#FFFFFF"
  error-tint: "#EF4444"
  info: "#2563EB"
  on-info: "#FFFFFF"
  info-tint: "#3B82F6"
  neutral: "#52525B"
  on-neutral: "#FFFFFF"
  dark:
    background: "#090909"
    on-background: "#F5F5F5"
    surface: "#111111"
    on-surface: "#F5F5F5"
    surface-2: "#191919"
    surface-3: "#222222"
    surface-variant: "#191919"
    on-surface-variant: "#A1A1AA"
    border: "#2B2B2B"
    outline: "#2B2B2B"
    text-muted: "#71717A"
    primary: "#FFFFFF"
    on-primary: "#090909"
    secondary: "#222222"
    on-secondary: "#F5F5F5"
    glass-surface: "#191919"
    glass-border: "#3F3F46"
  light:
    background: "#F8F9FA"
    on-background: "#09090B"
    surface: "#FFFFFF"
    on-surface: "#09090B"
    surface-2: "#F1F3F5"
    surface-3: "#E9ECEF"
    surface-variant: "#F1F3F5"
    on-surface-variant: "#52525B"
    border: "#E4E4E7"
    outline: "#D4D4D8"
    text-muted: "#71717A"
    primary: "#18181B"
    on-primary: "#FFFFFF"
    secondary: "#E4E4E7"
    on-secondary: "#18181B"
    glass-surface: "#FFFFFF"
    glass-border: "#D4D4D8"
```

---

5. Typography

Use a clean sans-serif typeface.

Recommended:

- Inter
- Roboto
- SF Pro-style system typography where appropriate

Typography hierarchy:

Usage| Suggested Size
Large page title| 28–32 px
Section title| 20–24 px
Card title| 16–18 px
Body| 14–16 px
Secondary text| 12–14 px
Small metadata| 11–12 px

Guidelines:

- Prefer medium and semibold weights for headings.
- Use regular weight for body text.
- Use tabular numbers for telemetry values.
- Avoid excessively small labels.
- Ensure contrast and readability.

```yaml
typography:
  headline-lg:
    fontFamily: "Inter"
    fontSize: 28px
    fontWeight: 600
    lineHeight: 34px
    letterSpacing: -0.3px
  headline-md:
    fontFamily: "Inter"
    fontSize: 20px
    fontWeight: 600
    lineHeight: 26px
    letterSpacing: -0.2px
  title-md:
    fontFamily: "Inter"
    fontSize: 16px
    fontWeight: 500
    lineHeight: 22px
    letterSpacing: -0.1px
  body-md:
    fontFamily: "Inter"
    fontSize: 14px
    fontWeight: 400
    lineHeight: 20px
    letterSpacing: 0px
  body-sm:
    fontFamily: "Inter"
    fontSize: 12px
    fontWeight: 400
    lineHeight: 18px
    letterSpacing: 0px
  label-md:
    fontFamily: "Inter"
    fontSize: 13px
    fontWeight: 500
    lineHeight: 18px
    letterSpacing: 0.1px
  label-sm:
    fontFamily: "Inter"
    fontSize: 12px
    fontWeight: 500
    lineHeight: 16px
    letterSpacing: 0.2px
  mono-lg:
    fontFamily: "Spline Sans Mono"
    fontSize: 24px
    fontWeight: 600
    lineHeight: 30px
    letterSpacing: -0.5px
  mono-sm:
    fontFamily: "Spline Sans Mono"
    fontSize: 12px
    fontWeight: 400
    lineHeight: 16px
    letterSpacing: 0px
```

---

6. Layout and Spacing

Use a consistent 4 px spacing system.

Suggested spacing scale:

- 4 px: micro spacing.
- 8 px: compact spacing.
- 12 px: small spacing.
- 16 px: standard spacing.
- 20 px: medium spacing.
- 24 px: large spacing.
- 32 px: section spacing.

Use consistent screen padding, generally 16–20 px on smartphones.

Cards should have:

- Rounded corners.
- Subtle borders.
- Clear internal spacing.
- Consistent alignment.
- Readable content hierarchy.

Avoid excessive nesting of cards.

```yaml
spacing:
  micro: 4px
  compact: 8px
  sm: 12px
  md: 16px
  lg: 20px
  xl: 24px
  section: 32px
```

```yaml
rounded:
  sm: 8px
  DEFAULT: 12px
  md: 16px
  lg: 20px
  xl: 24px
  full: 9999px
```

---

7. Liquid Glass Design Language

Liquid Glass is a supporting visual treatment, not the entire interface.

7.1 Glass Usage

Use subtle glass effects for:

- Floating bottom navigation.
- Floating action elements.
- Modal backgrounds.
- Bottom sheets.
- Contextual overlays.
- Selected floating controls.

7.2 Solid Surface Usage

Prefer solid surfaces for:

- Data cards.
- Tables and lists.
- Settings.
- Device information.
- Forms.
- Configuration sections.

7.3 Glass Guidelines

- Use restrained background blur.
- Keep text contrast high.
- Use subtle translucent borders.
- Avoid excessive glow.
- Avoid making content difficult to read.
- Preserve visual hierarchy in both dark and light themes.

---

8. Navigation Architecture

JustLynk has two navigation levels:

1. Global Navigation.
2. Project Navigation.

8.1 Global Navigation

Use a floating bottom navigation bar.

Primary navigation:

1. Live
2. Projects
3. Templates
4. Settings

Account and profile actions can be accessed from the profile/avatar area in the top bar or Settings.

Live

Default landing page after login.

It opens the project that most recently received telemetry from a controller.

Projects

Displays all user projects.

Templates

Contains reusable dashboard templates.

Settings

Contains application-wide preferences and configuration.

8.2 Project Navigation

When a user enters a project, expose project-specific navigation.

Project sections:

1. Dashboard
2. Activity
3. Devices
4. Variables
5. Automations
6. Event Logs
7. Project Settings

Use a compact mobile-friendly navigation pattern. A project navigation menu, tab selector, or contextual navigation sheet may be used depending on screen space.

Do not display every project section as a permanent bottom navigation item.

8.3 Navigation Behavior

- Preserve the selected project when switching between project sections.
- Make the current location obvious.
- Provide a clear way to return to the global Projects page.
- Avoid deeply nested navigation.
- Preserve unsaved builder changes when navigating only if the user explicitly chooses to keep them.

---

9. Screen Specifications

9.1 Live Page

Purpose: provide quick access to the most recently active project.

This is the default landing page.

Content:

- Project name.
- Project connection status.
- Last telemetry received.
- Important live widgets or selected project highlights.
- Quick access to the project dashboard.
- Quick project switching.
- Device connection summary.

The Live page is not a global analytics dashboard.

If no project has received telemetry yet:

- Show an empty state.
- Explain that no active project is available.
- Provide a Create Project action.
- Provide a way to view existing projects.

9.2 Projects Page

Purpose: manage all user projects.

Content:

- Project cards.
- Project name.
- Project description.
- Device count.
- Connection status.
- Last activity.
- Search.
- Sorting and filtering.
- Create Project action.

Project cards should be visually distinct but compact enough for mobile.

Project creation should use a simple guided form.

Suggested fields:

- Project name.
- Description (optional).
- Project icon or image (optional).

9.3 Project Dashboard

Purpose: monitor and control connected devices.

This is the normal dashboard viewing experience.

Content:

- Project title.
- Connection indicator.
- Dashboard selector if multiple dashboards exist.
- Widget grid.
- Dashboard actions.
- Edit Dashboard action.

The dashboard should feel visual and interactive.

Users should be able to interact with widgets without accidentally entering edit mode.

Support multiple dashboards per project as a future-compatible design.

9.4 Dashboard Builder

Purpose: create and customize dashboard layouts.

Use a dedicated full-screen editor.

Do not use inline editing as the primary builder experience.

Builder Layout

Top area:

- Back button.
- Dashboard name.
- Undo.
- Redo.
- Save action.

Main area:

- Editable grid canvas.
- Existing widgets.
- Selected widget indicators.
- Drag and resize handles.

Bottom or floating toolbar:

- Add Widget.
- Widget Properties.
- Layout options.
- Preview.

Keep the canvas as the main focus.

Builder Interaction

Users can:

- Add widgets.
- Select widgets.
- Move widgets.
- Resize widgets.
- Configure widgets.
- Delete widgets.
- Duplicate widgets.
- Undo changes.
- Redo changes.
- Save the dashboard.

Grid System

Use a consistent grid system.

The grid should:

- Support multiple widget dimensions.
- Snap widgets to grid positions.
- Prevent unwanted overlaps.
- Maintain predictable spacing.
- Adapt to different smartphone widths.
- Store layout information independently from screen pixels.

Avoid free-positioning as the default behavior.

Hybrid Resizing

Use both preset sizing and manual resizing.

Preset options:

- Small
- Medium
- Large
- Full Width

Manual resizing:

- Display resize handles when a widget is selected.
- Allow drag-based resizing.
- Snap to the grid.
- Enforce minimum and maximum dimensions.
- Provide visual feedback during resizing.

The preset sizes should be based on grid dimensions rather than fixed pixel dimensions.

Widget Selection

A selected widget should display:

- Selection border.
- Resize handles.
- Contextual actions.
- Properties action.

Avoid permanently displaying resize handles on every widget.

Widget Library

Open the widget library using a bottom sheet.

Organize widgets into categories:

Display

- Value
- Label
- Gauge
- Chart
- LED Indicator
- Temperature
- Image

Control

- Button
- Switch
- Slider
- Joystick

Advanced

- Map
- Additional specialized widgets in the future

Widget selection should show:

- Widget name.
- Icon or preview.
- Short description.

Widget Configuration

Open widget configuration through a modal or bottom sheet.

Possible configuration fields:

- Widget title.
- Variable binding.
- Data type compatibility.
- Display format.
- Unit.
- Min/max values.
- Color.
- Refresh behavior.
- Widget-specific properties.

Only display configuration fields relevant to the selected widget.

Builder Save Behavior

Provide clear save status:

- Unsaved changes.
- Saving.
- Saved.
- Save failed.

Do not silently discard changes.

9.5 Activity Page

Purpose: display analytics and telemetry activity for one project.

Content:

- Total telemetry received.
- Online/offline device summary.
- Data transmission rate.
- Uptime.
- Historical telemetry charts.
- Activity over time.
- Variable update history.

Time filters:

- Last hour.
- Last 24 hours.
- Last 7 days.
- Custom range.

The Activity page should prioritize charts and understandable statistics.

Keep technical details accessible without overwhelming the main view.

9.6 Devices Page

Purpose: manage controllers connected to the project.

Content:

- Device list.
- Device name.
- Connection status.
- Last seen.
- Protocol.
- Device details.
- Firmware information when available.
- Credential management.

Device actions:

- Register device.
- View device details.
- Disable device.
- Revoke credentials.
- Regenerate credentials.

Show clear confirmation dialogs for destructive actions.

9.7 Variables Page

Purpose: manage project variables used by devices and widgets.

Content:

- Variable name.
- Variable ID.
- Data type.
- Direction.
- Current value.
- Last updated.
- Linked widgets.

Variable types:

- Boolean.
- Integer.
- Float.
- String.
- Other supported structured types in the future.

Variable direction:

- Device to Cloud.
- Cloud to Device.
- Bidirectional.

Actions:

- Create variable.
- Edit variable.
- Delete variable.
- View variable details.
- Copy variable ID.

Example variables:

Name| Type| Direction
temperature| Float| Device → Cloud
soil_moisture| Integer| Device → Cloud
pump_status| Boolean| Bidirectional

Use clear labels and avoid exposing technical identifiers as the primary visual content.

9.8 Automations Page

Purpose: create rules that automate device behavior.

Use a simple trigger-condition-action model.

Example:

IF soil_moisture < 30
THEN pump_status = true

Content:

- Automation list.
- Automation status.
- Trigger configuration.
- Condition configuration.
- Action configuration.
- Execution history.

Make the creation flow understandable for non-developers.

Advanced expressions can be introduced progressively.

9.9 Event Logs Page

Purpose: provide technical event history.

Example events:

- Device connected.
- Device disconnected.
- Variable updated.
- Command sent.
- Automation executed.
- Authentication error.
- Protocol error.

Content:

- Timestamp.
- Event type.
- Device or variable reference.
- Status.
- Event details.

Support filtering and searching.

Keep Event Logs separate from Activity:

- Activity focuses on analytics.
- Event Logs focuses on individual technical events.

9.10 Project Settings

Content:

- General information.
- Project credentials.
- Device access.
- API access.
- Protocol configuration.
- Project preferences.
- Dashboard defaults.
- Delete project.

Sensitive credentials should be hidden by default.

Only reveal newly generated secrets when appropriate, and provide a clear copy action.

9.11 Templates Page

Purpose: help users create dashboards quickly.

Content:

- Template categories.
- Template preview.
- Template description.
- Widget list.
- Apply Template action.
- User-created templates.

Templates should not require users to recreate common dashboard layouts manually.

9.12 Global Settings

Sections:

Appearance

- Dark mode.
- Light mode.
- System theme.
- Accent color picker.

Server

- Official JustLynk Cloud.
- Custom server URL.
- Server connection status.
- Server information.

Notifications

- Connection notifications.
- Automation alerts.
- Device status notifications.

Preferences

- Language.
- Default landing page.
- General app preferences.

Security

- Account security.
- Session management.

About

- Application version.
- Open-source information.
- License information.

---

10. Server Selection Experience

JustLynk supports official cloud and compatible self-hosted servers.

Users should be able to select a server during onboarding or through Settings.

Server options:

- Official JustLynk Cloud.
- Custom server.

For custom servers:

- Enter server URL.
- Validate server compatibility.
- Display server name and version when available.
- Display connection status.
- Allow saving and switching servers.

The server selection experience should be simple and understandable.

Do not require users to understand backend infrastructure to connect to a server.

---

11. Widget Design System

Widgets are the main building blocks of dashboards.

Every widget should follow a consistent component structure.

11.1 Common Widget Properties

- Widget title.
- Widget type.
- Variable binding.
- Current value.
- Unit.
- Loading state.
- Empty state.
- Error state.
- Selected state (builder only).

11.2 Widget Categories

Display Widgets

Value
Displays a numeric or textual value.

Gauge
Displays a value within a visual range.

Chart
Displays historical telemetry.

LED Indicator
Displays a boolean or status value.

Temperature
Displays temperature with a clear unit.

Label
Displays text.

Image
Displays an image.

Control Widgets

Button
Sends a configured command.

Switch
Controls a boolean variable.

Slider
Changes a numeric variable.

Joystick
Provides interactive directional control.

Advanced Widgets

Map
Displays location-related information.

Additional widgets can be introduced later.

11.3 Widget States

Every interactive widget should support:

- Normal.
- Selected.
- Loading.
- Disabled.
- Error.
- No data.
- Offline.

Do not rely on color alone to communicate status.

---

12. Components

Build a reusable visual component system.

Core components:

- Primary Button.
- Secondary Button.
- Icon Button.
- Floating Bottom Navigation.
- Project Card.
- Device Card.
- Variable List Item.
- Status Indicator.
- Data Card.
- Chart Container.
- Widget Container.
- Bottom Sheet.
- Modal Dialog.
- Search Field.
- Filter Chip.
- Empty State.
- Loading Indicator.
- Error State.
- Toast / Snackbar.

Maintain consistent border radius, typography, spacing, and interaction behavior.

---

13. Interaction and Animation

Animations should be subtle and purposeful.

Recommended interactions:

- Smooth page transitions.
- Bottom sheet slide animations.
- Modal fade and scale.
- Widget selection feedback.
- Drag and resize feedback.
- Button press feedback.
- Loading transitions.
- Live data value transitions.

Avoid excessive animations that distract from telemetry.

Animations must not interfere with frequent device updates.

Respect reduced-motion preferences where possible.

```yaml
motion:
  press:
    duration: 100ms
    delay: 0ms
    timingFunction: ease-out
  state-change:
    duration: 150ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
  sheet-enter:
    duration: 250ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
  sheet-exit:
    duration: 180ms
    delay: 0ms
    timingFunction: cubic-bezier(0.3, 0, 1, 1)
```

---

14. Responsive Behavior

Mobile is the primary design target.

For smartphone layouts:

- Use single-column page structures where appropriate.
- Use compact cards.
- Use bottom sheets for secondary actions.
- Keep important actions reachable.
- Avoid horizontal scrolling unless it is clearly appropriate.
- Maintain readable chart labels.
- Support different screen widths.

For future tablet and desktop layouts:

- Adapt navigation.
- Use additional horizontal space.
- Allow wider dashboard grids.
- Consider side panels for builder properties.
- Preserve the same visual language.

Do not force mobile layouts onto desktop.

---

15. Accessibility and Usability

- Maintain readable contrast.
- Use sufficiently large touch targets.
- Provide labels for icon-only buttons.
- Do not use color as the only status indicator.
- Make destructive actions explicit.
- Provide clear loading and error feedback.
- Ensure text scales appropriately.
- Keep interaction patterns predictable.

---

16. Flutter Implementation Guidance

The design should be practical to implement using Flutter.

Design with reusable components and clear separation between:

- Global application navigation.
- Project navigation.
- Dashboard viewing.
- Dashboard editing.
- Widget configuration.
- Data visualization.
- Settings.

Use responsive layout constraints rather than hardcoded screen dimensions.

Dashboard grid dimensions should be represented as logical grid units, not raw device pixels.

The same widget definition should support both:

- Normal dashboard rendering.
- Builder preview and editing.

Use consistent theme tokens for:

- Colors.
- Typography.
- Spacing.
- Border radius.
- Elevation.
- Glass effects.

Do not introduce a different visual style for individual pages.

---

17. Initial Design Deliverables

Create the following screens first.

Phase 1 — Core Experience

1. Live Page.
2. Projects Page.
3. Project Dashboard.
4. Dashboard Builder.
5. Widget Library Bottom Sheet.
6. Widget Configuration Modal.

Phase 2 — Project Management

7. Activity Page.
8. Devices Page.
9. Variables Page.
10. Project Settings.

Phase 3 — Advanced Features

11. Automations Page.
12. Event Logs Page.
13. Templates Page.
14. Global Settings.
15. Server Selection.


Design Review Checklist
- Before finalizing a screen, verify:
- Does it follow the monochrome visual identity?
- Is the accent color used consistently?
- Is glass used selectively?
- Is the screen comfortable on Android?
- Are touch targets sufficiently large?
- Is the navigation understandable?
- Are empty, loading, offline, and error states considered?
- Does the screen use consistent components?
- Can the design be implemented with Flutter?
- Does it remain usable when the accent color changes?

---

18. Instructions for AI Design Tools
When generating designs from this document:
1. Always prioritize mobile-first Android layouts.
2. Use approximately 393 × 852 px as the initial design frame.
3. Do not generate desktop-first interfaces.
4. Maintain consistent navigation across screens.
5. Maintain the same design tokens and component language.
6. Prefer subtle Liquid Glass over excessive glassmorphism.
7. Use a black monochrome foundation.
8. Keep accent colors customizable.
9. Make the dashboard visually interactive.
10. Treat the Dashboard Builder as a separate editing experience.
11. Use hybrid widget resizing: preset sizes and manual drag resizing.
12. Use bottom sheets and modals for mobile configuration.
13. Do not invent additional main navigation sections without a clear product reason.
14. Prioritize usability and implementation feasibility over decorative visuals.


Final design goal: JustLynk should feel like a polished, modern IoT application that is easy to use on a smartphone while remaining flexible enough for advanced device monitoring and control.

## Components

Component implementations live as individual HTML sticker sheet files in
`components/`. Each file contains the canonical, styled HTML components with
`<!-- COMPONENT: name -->` comment markers. Read each file before use.

- **Badge** → `@components/badge.html` — `badge-numeric`, `badge-dot`
- **Button** → `@components/button.html` — `button-primary`, `button-icon`, `button-with-icon`
- **Card** → `@components/card.html` — `card-elevated`, `card-action`, `card-interactive`, `card-interactive-2`
- **Toggle** → `@components/toggle.html` — `toggle-standard`, `toggle-label`, `toggle-description`
- **Typography** → `@components/typography.html` — `typography-display`, `typography-body`, `typography-label`
