# Senda app

`package:senda/main.dart` exports `SendaApp`. Launch with `const SendaApp()`.
Host tests can pass `SendaApp(load: () async => state)` to inject a fresh
`LearningState`. The app owns that instance, listens for changes, refreshes
the day on resume and applies both themes from `ui/kit.dart`.

Import `package:senda/app/course_overview.dart` from Learn, Profile or Settings.

```dart
Future<void> showCourseOverview(BuildContext context, LearningState state)
```

The overview shows Spanish progress and lets the learner start or resume
the current lesson. Jump ahead lists later units for a checkpoint. Tapping a
locked lesson in a later unit offers the same check on the path. Passing and
confirming opens the first lesson of that unit without completing earlier ones.

## Shell

The shell provides a Scaffold, SafeArea and fixed bottom navigation. Each tab
owns its top bar and scrolling content. Use the supplied `LearningState` and
the root Navigator for pushed screens. The shell preserves visited tabs while
switching and returns to Learn on Android back from another tab.

The app sets transparent Android system bars and contrasting icons. A route
that always paints a dark background in both themes can wrap its Scaffold
in `AnnotatedRegion<SystemUiOverlayStyle>` with
`value: systemBarsFor(Brightness.dark)` from `app/system_bars.dart`.

| Tab | Widget | Import under lib/ |
| --- | --- | --- |
| Learn | LearnScreen(state: state) | learn/learn_screen.dart |
| Quests | QuestsScreen(state: state) | goals/goals_screen.dart |
| League | LeagueScreen(state: state) | goals/goals_screen.dart |
| Talk | TalkScreen(state: state) | talk/talk_screen.dart |
| Practice | PracticeScreen(state: state) | practice/practice_screen.dart |
| Profile | ProfileScreen(state: state) | profile/profile_screen.dart |

Get Started opens a daily XP goal and optional name before Learn. The learner
can start immediately or take a placement test. Declining placement keeps the
setup draft, and accepting saves the starting unit with the name and goal.
Try Spanish opens Learn immediately with the existing goal.
