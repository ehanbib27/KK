# DESIGN.md: Kamus Kutai

Dial: ENERGY 1 / RHYTHM 2 / MOTION 1

## Identity & Audience
Kamus Kutai is a calm, editorial digital lexicon for Kutai–Indonesian vocabulary, designed for learners, speakers, and researchers reading on mobile and web.

## Color Palette (`lib/core/theme/app_theme.dart`)
- **Primary (`#2C432D` light / `#A2BAA0` dark)**: Deep forest green inspired by Kutai riverine heritage; used for headlines, primary actions, and active navigation states.
- **Secondary (`#5B623C` light / `#B2BA92` dark)**: Muted olive accent used sparingly for category counts, example callout borders, and secondary labels.
- **Surface (`#F8FBED` light / `#171918` dark)**: Warm cream paper in light mode and low-glare warm charcoal in dark mode to keep long reading comfortable.
- **Interactive border & focus contrast**: `outline` >= 3:1 non-text contrast in light and dark mode; `primary` 2px focus border.

## Typography & Hierarchy
- System sans-serif with clear scale contrast (`headlineLarge` / `headlineMedium` for lemma and screen titles, `bodyMedium` at `1.45-1.6` line height for definitions).
- Sentence-case labels with standard tracking are preferred over wide-tracked uppercase eyebrows to keep reading calm and un-templated.

## Layout, Rhythm & Cards (`RHYTHM 2`)
- **Three-tier responsive navigation**: `NavigationBar` < 680px phone, compact `NavigationRail` 680-1023px tablet, extended `NavigationRail` >= 1024px desktop, plus `ResponsiveContent` max-width reading column.
- **Home**: Adds deterministic "Kata hari ini" spotlight with "Kata acak" discovery, followed by horizontal recent searches, a featured Kutai word, and a Mahakam cultural note.
- **Category**: Highlights the leading category as a full-width featured card before the responsive multi-column grid, establishing visual hierarchy rather than repeating identical tiles.
- **Dictionary**: Compact horizontal category/letter strips plus part-of-speech & sort menus so entries appear above the fold.
- **Detail**: Hides empty example/translation cards and adds "Kata serumpun" related words.
- **Favorites, Study, Suggestions, Profile**: Adds flashcard practice (`StudyScreen`), local suggestion management (`SuggestionsScreen`), and JSON archive clipboard backup.
- **Border Radii**: `24px` for focal hero/detail containers, `18px` for interactive list/grid cards, and `12px` for nested example callouts.
