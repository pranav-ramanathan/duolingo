# Senda learning state

Import `package:senda/core/model.dart`. All public models below are exported there.
The only course is Spanish. `load()` reads `assets/course/es.json` offline.
`course` is the single entry in `courses`.
Pass one course to `inMemory` for host tests.

Content models have named, required constructor arguments matching their fields.
`Phrase.alternatives` defaults to an empty list. IDs use the language code and
zero-based indices, for example `es/0`, `es/0/1`, and `es/0/1/2`.
Append new units to the end of the course. Existing indices keep completed
lessons, review history and claimed chests tied to the same content.

```dart
Course       // String code, name, locale; List<CourseUnit> units; List<Lesson> get lessons
CourseUnit   // String id, title, guide; List<Lesson> lessons
Lesson       // String id, title; List<Phrase> items
Phrase       // String id, target, english, tip; List<String> alternatives
Course.fromJson(Map<String, dynamic> json)

// LearningState extends ChangeNotifier
static Future<LearningState> load({AssetBundle? bundle, DateTime Function()? now,
  Future<SharedPreferences> Function()? openPreferences})
LearningState.inMemory({required List<Course> courses, DateTime Function()? now})

static const int maxLearners = 6
int get learnerId
Map<int, String?> get learners
LearningState get activeLearner
bool nameTaken(String name, {bool includeCurrent = true})
Future<bool> addLearner(String name)
Future<bool> switchLearner(int id)

List<Course> get courses
Course get course
Lesson get currentLesson
int get currentUnit // zero-based unit containing currentLesson
Set<String> get completed, legendary, mistakes, claimedChests, completedRoleplays
List<Phrase> get reviewItems, learnedWords
String get name
int get xp, todayXp, streak, gems, goal, lessonsToday, perfectToday
bool get sound, dark, onboarded
bool isUnlocked(Lesson lesson)
Future<void> complete(Lesson? lesson, {required Set<String> correct,
  required Set<String> missed, required int xp, bool legendary = false})
Future<void> configure({String? name, int? goal, bool? sound, bool? dark,
  bool? onboarded, int? startingUnit})
Future<bool> claimChest(String unitId)

// Additional APIs
Future<void> completeRoleplay(String id, {int xp = 10, RoleplayRecap? recap})
Map<String, RoleplayRecap> get roleplayRecaps
Future<void> clearRoleplayRecaps()
List<Phrase> get dueItems
bool get saveFailed
int xpOn(DateTime date)
bool get studiedToday, streakRepairUsedThisMonth
StreakRepair? get streakRepair // ({DateTime missedDay, int restoredStreak})
Future<bool> repairStreak(StreakRepair offer)
int get streakFreezes
static const int freezeCost = 50
static const int maxFreezes = 2
Future<bool> buyFreeze()
List<DailyQuest> get quests
DailyQuest // String id, title; int progress, target, reward; bool claimed, isComplete
Future<bool> claimQuest(String id)
double get goalProgress // 0.0 to 1.0
bool get goalClaimed
Future<bool> claimGoal()
static const int goalReward = 10
static const int chestReward = 20
Future<void> refreshDay() // call on resume if needed
```

Dates use local calendar days. A freeze automatically covers
a skipped day without adding activity. All claims return true only on payout.
Pass phrase IDs to `complete`, with a null lesson for practice. A missed ID
wins if it also appears in correct. Empty or foreign answers earn nothing.
Only lessons count toward `lessonsToday` and `perfectToday`. Practice earns XP.
A roleplay awards XP once per learner and caller-supplied ID. Stories and
radio episodes use the separate `library/` prefix.

Anyone using the device can select a learner. The original profile keeps ID 0
and its existing save keys. A null name reserves an unreadable profile. Adding
or switching waits for pending saves and returns false if saving fails.
On success, follow `activeLearner` and dispose the old state after its screens
unmount. Callbacks from the previous visit can no longer change progress.

### Conversation recaps

The optional `courses.es.roleplayRecaps` map lives beside `roleplays` in
each profile. Existing v1 saves load without conversion. Missing or invalid
details leave the original completion and XP intact. Talk displays a model
dialogue when only the completion ID is available. Library IDs beginning
with `library/` do not participate in recaps.

Each completed scene can keep its latest call or chat, up to 36 scenes in
order of last practice. A retry replaces the recap without recording activity
or awarding XP twice. The only per-turn data is the zero-based approved
reply index and three flags for retry, help and model wording. There are at
most eight turns with indices 0–15. Keep the order of existing turns and
replies stable when adding Spanish content. Typed text, dictated text,
recordings and failed answers never enter these records.

`clearRoleplayRecaps()` removes the active learner’s details from both
alternating save slots. It retains completion IDs, XP and all other progress.
The usual save failure indicator and retry on resume apply to both writes.

`reviewItems` includes every attempted phrase, with mistakes first and the
earliest due dates next. `dueItems` includes only mistakes and phrases due
today or earlier. `learnedWords` lists phrases answered correctly in at least
one session without a miss on that phrase.
Correct reviews are due after 1, 3, 7, 14, 30, then 60 days. A miss resets the
interval. Early practice keeps the due date.

New profiles start with zero progress, gems and freezes. The daily goal defaults
to 20 XP. Daily quests award 5 gems each for 30 XP, two lessons and a perfect
lesson. A chest unlocks after every lesson in its unit. A purchased freeze
protects a later missed day and adds no XP or streak day.
If travel moves the date back and the learner studies on that protected day,
the app returns the freeze. It refunds the cost if both slots are full.

Pass a zero-based `startingUnit` only after the learner confirms placement
or a passed checkpoint. Earlier, current and out-of-range units leave the
path unchanged. Earlier lessons remain playable and earn credit only when
studied. The optional unit ID lives in course progress alongside actual lesson
completions. Older saves without it resume at the first unfinished lesson.

One free repair is available per local calendar month. After automatic freezes,
only an uncovered yesterday that reconnects to earlier study is eligible.
The offer includes today's study if present. Confirm the current offer to
bridge the gap without adding activity, XP, a streak day or quest progress.
The confirmation month pays for the repair, even on the first of a month.
Duplicate and stale offers return false. Studying on a repaired date after
travel counts as real activity and leaves the repair spent.

If a write fails, `saveFailed` stays true until the next successful write.
`refreshDay()` retries failed writes. If the device cannot open preferences,
the session stays playable in memory with `saveFailed` true. Restart the app to
reopen preferences. Host tests can supply a bundle, clock and preferences opener.
