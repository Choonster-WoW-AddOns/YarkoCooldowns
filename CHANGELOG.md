## 4.8

- Use `CreateVector2D` in `Curve:SetPoints`
- Use `DurationTextBinding` to automatically update cooldown text
- Move scale, visibility, alpha and parent frame checks from `OnUpdate` to `StartCooldown`
- Remove `Cooldown:HookScript` calls to avoid secret aspect errors
- Remove commented-out code
- Remove unused counter frame fields

## 4.7

- Update to support secret restrictions added in 12.0.0
- Update to support 12.0.1 hotfix cooldown changes
- Bump TOC Interface version to 12.0.7
- Partially restore scaling functionality
  - Text will be scaled based on action button width and action button effective scale (only for Bartender), but not remaining duration or text width
- Publish packaged AddOn as build artifact

## 4.6

- Allow disabling cooldown count for WeakAuras icons

## 4.5.3

- Fix Profession Trait Progress Bars not being ignored

## 4.5.2

- Ignore Profession Trait Progress Bars

## 4.5.1

- Fix some default UI AddOns not being ignored

## 4.5

- Ignore Faction Renown and Profession Specialization progress bars
- Update to new Settings system
- Bump TOC Interface version to 10.0.0

## 4.4.1

- Fix incorrect variable name

## 4.4

- Ignore default UI elements that use Cooldown widgets but aren't cooldowns
- Bump TOC Interface version to 9.0.2
- Add TOC properties, changelog, .pkgmeta and GitHub Actions workflow for the BigWigs packager script
  - https://github.com/BigWigsMods/packager/wiki/GitHub-Actions-workflow

## 4.3.2

- Update to 7.1

## 4.3.1

- Updated toc to 50400

## 4.3

- Changed action bar button handling to use cooldown event

## 4.2.4

- TOC to 50300

## 3.0.2

- Fixed problem with counter scaling when running with Bartender4.
- Removed support for ButtonFacade since ButtonFacade is now Masque.

## 2.1

- Added options to disable cooldown number flashing and how many seconds to flash
- Removed upper limit for setting how many seconds to show seconds.
- Fixed problems with cooldown text sizing
