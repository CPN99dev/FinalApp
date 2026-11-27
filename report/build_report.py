"""Builds the Word report for Topic 19. Run: python -I build_report.py <template.docx> <output.docx>"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from docbuilder import Report  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
IMG = os.path.join(HERE, "img")
SHOT = os.path.join(IMG, "shots")


def s(name):
    return os.path.join(SHOT, name + ".png")


r = Report(sys.argv[1])
r.set_language("en-US")

# ---------------- Cover ----------------
r.set_cover(0, "POSTS AND TELECOMMUNICATIONS INSTITUTE OF TECHNOLOGY")
r.set_cover(1, "FACULTY OF MULTIMEDIA")
r.set_cover(5, "COURSE PROJECT REPORT: MOBILE APPLICATION DEVELOPMENT", highlight=True)
r.set_cover(6, "Topic 19: Campus Building Energy Dashboard")
r.set_cover(10, "Team: Group 3")
r.set_cover(12, "Students: ", run=0)
r.set_cover(15, "Lecturer: ……………………………", highlight=True)
r.set_cover(16, "Class group: ……", highlight=True)
r.set_cover(22, "HANOI - 2026")
r.set_cover(23, "TABLE OF CONTENTS")

# ---------------- Preface ----------------
r.h1("PREFACE")
r.para("Electricity is one of the largest running costs of a university. Each building has dozens of classrooms, "
       "computer labs and halls, and most rooms have their own electricity meter. The facilities team reads these "
       "meters several times a day, but the number on a meter is cumulative. To find out how much a room used in a "
       "day, someone has to subtract consecutive readings and add the differences up. Doing this by hand in a "
       "spreadsheet is error-prone, especially when a reading was written down wrongly or the same time was entered "
       "twice.")
r.para("For Topic 19 our group built Campus Energy, a mobile app written in Flutter. It loads a sample set of "
       "readings for two buildings and computes consumption per room and per floor. Abnormal readings are flagged "
       "for review. Users can set a daily limit for each room, compare two periods of the same length, and view "
       "consumption on a 3D model of the buildings. All data is stored on the device in SQLite, and UI choices are "
       "kept in SharedPreferences, so the app reopens on the screen the user was looking at.")
r.para("The report covers the problem, the users, the functional requirements, the navigation map, the data model, "
       "why we chose Flutter and the main implementation techniques. The testing section uses screenshots taken "
       "from the app running on an Android emulator, together with a table of expected and actual results. The "
       "last section lists who did what.")
r.para("Our time and experience were limited, so the report surely has shortcomings. We would be grateful for any "
       "comments that help us improve the app.")
r.para("Thank you very much!")
r.page_break()

r.h1("MAIN CONTENT")

# ---------------- 1. Problem ----------------
r.h2("I. Problem and users")
r.h3("1. Problem statement")
r.para("Each electricity meter belongs to one room, identified by building, floor and room number. Staff read the "
       "meters at fixed times and record the reading time and the kWh value shown on the meter. Because the value "
       "is cumulative, the energy used between two readings equals the later reading minus the earlier one. Given "
       "a list of such readings, the app has to:")
r.bullet("compute consumption per room, per floor and per day for a period the user picks;")
r.bullet("detect invalid readings: a value lower than the previous reading (a cumulative meter cannot go down) and "
         "two records with the same reading time;")
r.bullet("warn about days on which a room exceeded a user-defined threshold and let the user note the reason after "
         "checking;")
r.bullet("compare two periods with the same number of days, and say clearly when the baseline is zero so no "
         "percentage can be computed.")
r.para("The assignment allows working with sample data on a single device. We generated a data set with 2 "
       "buildings (A1, A2), 3 floors each and 2 rooms per floor: 12 rooms and 12 meters in total. Readings are taken "
       "at 00:00, 08:00 and 16:00 every day from 01/11/2026 to 00:00 on 15/11/2026, which gives 43 readings per "
       "meter.")

r.h3("2. Target users")
r.para("The main users are the university's facilities staff. They need to see quickly which rooms and floors use "
       "the most electricity, check unusual days and enter new readings when they go round the meters. The second "
       "group is the energy officer, who compares one week with another to see whether saving measures work. Both "
       "groups use the same screens, so the app has no role switching.")

r.h3("3. Functional requirements")
r.para("Table 1 lists the requirements of the assignment and where the app meets them.")
r.table(
    ["No.", "Requirement", "How the app meets it", "Screen"],
    [
        ["1", "Meter directory", "Stores building, floor, room, meter ID, reading time and kWh value. The sample data "
              "covers 12 rooms × 14 days. There are forms to add a meter and to enter a new reading.", "Meters"],
        ["2", "Consumption", "Sorts each meter's readings by time and subtracts consecutive readings. Decreasing "
              "readings and duplicate timestamps are flagged and left out of the calculation.",
         "Review, Meter readings"],
        ["3", "Dashboard", "Bar chart by room or by floor for the selected period. Tapping a bar or a row opens the "
              "detail; tapping a day there shows the raw readings.", "Overview, Room/floor/day detail"],
        ["4", "Period comparison", "Pick a scope, a period length (1, 3 or 7 days) and the start day of each period. "
              "Shows the absolute change, the percentage, and a separate message when the baseline is zero.",
         "Compare"],
        ["5", "Thresholds", "A kWh/day threshold per room. Days over it are shown in red on the chart and in the list; "
              "the user can add a review note.", "Room detail, Day detail, Review"],
        ["6", "Persistence", "Readings, thresholds and notes are stored in SQLite. Filters, period, tab and the open "
              "detail screen are stored in SharedPreferences and restored on the next launch.", "Whole app"],
        ["7", "3D extension", "A box model of the two buildings. Each room is coloured by its consumption on day A, "
              "day B or the difference B - A; sliders pick the days.", "3D Model"],
    ],
    [1.1, 2.9, 8.2, 3.6], caption="Functional requirements and the matching screens", center_cols=(0,))
r.para("We also set three non-functional requirements: an English user interface, validation of every input field "
       "before saving, and fully offline operation, since all data lives on the device.")

# ---------------- 2. Framework ----------------
r.h2("II. Framework and technology")
r.h3("1. Why Flutter")
r.para("The assignment allows Flutter or React Native. We chose Flutter 3.50.1 (Dart 3.14) for these reasons:")
r.bullet("Most of the work in this topic is calculation on data and drawing charts. Dart is strongly typed, unit "
         "tests for the calculation code are easy to write, and the `fl_chart` package already reports taps on "
         "individual bars.")
r.bullet("Flutter draws the whole UI with its own engine instead of the platform's native widgets, so an iOS build "
         "should have almost the same layout as the Android screenshots in this report.")
r.bullet("The 3D model can be drawn with Flutter's built-in `CustomPainter`, without embedding a WebView or a 3D "
         "engine. That is enough for a model made of a few dozen boxes.")
r.bullet("One code base builds both the Android APK and the iOS app. Our development machine runs Windows, so we "
         "tested on the Android Emulator; the iOS build has to be made on a Mac from the same source.")

r.h3("2. Packages")
r.table(
    ["Package", "Version", "Purpose"],
    [
        ["sqflite", "2.4.6", "SQLite database on Android and iOS: meters, readings, thresholds, notes."],
        ["shared_preferences", "2.5.6", "Saves UI choices: tab, building, grouping, period, open screen."],
        ["provider", "6.1.5", "Shares the `AppState` ChangeNotifier with all screens."],
        ["fl_chart", "1.3.1", "Bar charts with tap events and a dashed threshold line."],
        ["flutter_localizations", "SDK", "Date and time pickers in British English (day/month/year, 24-hour clock)."],
        ["path", "1.9.1", "Builds the database file path."],
        ["sqflite_common_ffi", "2.4.7", "Tests only: runs SQLite on the desktop to test saving and reopening."],
    ],
    [4.2, 2.2, 9.4], caption="Flutter packages used in the project")

r.h3("3. Source layout")
r.para("The code is split into layers. The calculation code does not depend on the UI, so it can be tested on its own.")
r.table(
    ["Folder / file", "Contents"],
    [
        ["lib/models.dart", "`Meter`, `Reading`, `RoomRef`, `DayRange` and the date/time formatting helpers."],
        ["lib/logic/consumption.dart", "Consumption rule, reading flags, daily totals, thresholds, period comparison."],
        ["lib/data/seed.dart", "Generates the fixed sample data (seed 19) with two planted faulty readings."],
        ["lib/data/database.dart", "Creates the SQLite tables, loads the sample data on first run, read/write calls."],
        ["lib/state/app_state.dart", "App state, aggregate queries, saving and restoring UI choices."],
        ["lib/screens/", "Screens: overview, details, compare, review, meters, 3D model."],
        ["lib/widgets/common.dart", "Period bar, shared bar chart, note dialog."],
        ["test/", "15 unit tests for the calculation and storage layers."],
    ],
    [5.5, 10.3], caption="Source code organisation")

# ---------------- 3. Navigation ----------------
r.h2("III. Screen design and navigation")
r.para("The app has 5 tabs in the bottom navigation bar. From the Overview tab the user drills down step by step: "
       "building → floor → room → day → raw readings. Figure 1 shows the paths between screens.")
r.figure(os.path.join(IMG, "navigation.png"), "Navigation map of the app", width_cm=15.5)
r.table(
    ["Screen", "Main functions"],
    [
        ["Overview", "Pick the period, filter by building, group by room or by floor. Three figures: total use, "
                     "readings to review, days over threshold. Bar chart and list."],
        ["Floor detail", "Daily chart for the whole floor and the list of its rooms."],
        ["Room detail", "Period total, set or edit the daily threshold, daily chart with the threshold line, list of "
                        "days, list of the room's meters."],
        ["Day detail", "Table of the reading intervals in the day (start reading, end reading, use), excluded readings "
                       "with the reason, review note."],
        ["Compare", "Pick the scope, period length and the start of periods A and B; absolute and percentage change, "
                    "day-by-day chart."],
        ["Review", "Two tabs: abnormal readings and days over threshold, each showing whether a note exists."],
        ["Meters", "Meter directory by building, readings of each meter, add a reading, add a meter."],
        ["3D Model", "One box per room coloured by consumption; choose day A and day B, drag to rotate."],
    ],
    [3.6, 12.2], caption="List of screens")

# ---------------- 4. Data ----------------
r.h2("IV. Data model")
r.h3("1. SQLite tables")
r.para("The database `campus_energy.db` has 4 tables (Figure 2). The `readings` table keeps raw readings exactly as "
       "entered, wrong ones included. The app never changes the original data; it only marks readings during the "
       "calculation, so the reviewer always sees the value that was recorded.")
r.figure(os.path.join(IMG, "datamodel.png"), "SQLite schema and the keys stored in SharedPreferences",
         width_cm=15.5)
r.table(
    ["Table", "Key", "Meaning"],
    [
        ["meters", "meter_id", "One meter: building, floor, room. A room may have several meters."],
        ["readings", "id; meter_id → meters", "One reading: time `ts` and value `kwh` (constraint kwh ≥ 0). "
                                               "Indexed on (meter_id, ts)."],
        ["thresholds", "room_key", "Daily kWh threshold of a room (constraint > 0)."],
        ["notes", "(target_type, target_key)", "Review note for one day of a room or for one flagged reading."],
    ],
    [2.6, 4.4, 8.8], caption="Table descriptions")
r.para("Reading times are stored as `yyyy-MM-ddTHH:mm` strings in local time. This format sorts correctly as text "
       "and is easy to read when the database file is opened with another tool.")

r.h3("2. Data stored in SharedPreferences")
r.para("Settings that only matter to the UI go to SharedPreferences and are written as soon as the user changes them:")
r.bullet("`ui.tab`, `ui.building`, `ui.groupBy`, `ui.periodStart`, `ui.periodEnd`: the open tab and the dashboard "
         "filters;")
r.bullet("`ui.openRoom`, `ui.openFloor`: the room or floor whose detail is open. The key is removed when the user goes "
         "back, so if the app is killed on a detail screen it reopens on that screen next time;")
r.bullet("`cmp.*`: scope, length and start days of the two periods on the Compare screen;")
r.bullet("`m3d.*`: day A, day B, colour mode and rotation angle of the 3D model.")

r.h3("3. Sample data")
r.para("The sample data is generated in `seed.dart` with a fixed random seed, so every install gets the same values. "
       "Each room has its own weekday consumption (9 to 34 kWh), which drops to 35% at weekends and is split across "
       "the slots 0h-8h, 8h-16h and 16h-24h in the ratio 12%, 58% and 30%. To have test cases ready, we planted:")
r.bullet("a 60% increase in computer lab A1-201 on 10/11 (a mock exam), used to show a day over the threshold;")
r.bullet("a reading on meter M-A1-102 at 08:00 on 06/11 that is 100 kWh too low, which creates a decrease;")
r.bullet("two records for meter M-A2-101 at 16:00 on 09/11;")
r.bullet("storeroom A2-302, unused in the first week (01/11 to 07/11), to test the zero-baseline case.")
r.para("On first run the SQLite `onCreate` callback creates the tables and inserts 12 meters and 517 readings in one "
       "batch.")

# ---------------- 5. Implementation ----------------
r.h2("V. Implementation")
r.h3("1. Consumption rule")
r.para("This is the core rule of the app, implemented in `analyzeMeter`. For each meter:")
r.bullet("Sort the readings by reading time. When two readings share a time, the one inserted first (smaller id) "
         "comes first.")
r.bullet("Walk through them, always comparing the current reading with the **last valid reading** before it (the "
         "reference reading).")
r.bullet("Same time as the reference: flag it as “Duplicate timestamp” and skip it.", level=1)
r.bullet("Lower than the reference: flag it as “Reading decreased” and skip it.", level=1)
r.bullet("Otherwise: create an interval equal to the current reading minus the reference, and make the current "
         "reading the new reference.", level=1)
r.bullet("Each interval counts towards the day on which it starts. Since readings are taken at 00:00, 08:00 and "
         "16:00, a day's use equals the next day's 00:00 reading minus that day's 00:00 reading.")
r.formula("Use(room, day) = Σ (later reading − earlier reading) over the intervals starting that day")
r.para("A flagged reading never becomes the reference, so the next interval starts from the last valid reading. "
       "The real energy is still counted in full; two intervals are simply merged into one. The main code:")
r.code("""
MeterAnalysis analyzeMeter(String meterId, Iterable<Reading> readings) {
  final sorted = readings.where((r) => r.meterId == meterId).toList()
    ..sort(compareReadings);                 // by ts, then by id
  final intervals = <EnergyInterval>[];
  final flags = <FlaggedReading>[];
  Reading? last;                             // last valid reading
  for (final r in sorted) {
    if (last == null) { last = r; continue; }
    if (r.ts.isAtSameMomentAs(last.ts)) {
      flags.add(FlaggedReading(r, FlagType.duplicateTimestamp, last));
      continue;
    }
    if (r.kwh < last.kwh) {
      flags.add(FlaggedReading(r, FlagType.decrease, last));
      continue;
    }
    intervals.add(EnergyInterval(last, r));  // kwh = r.kwh - last.kwh
    last = r;
  }
  return MeterAnalysis(meterId, sorted, intervals, flags);
}
""")
r.para("The use of a floor, a building or the whole campus is the sum of the intervals of every meter in that scope. "
       "`AppState` recomputes the analysis whenever the data changes; with about 500 readings this takes no "
       "noticeable time.")

r.h3("2. Worked example: room A1-201 on 10/11/2026")
r.para("Room A1-201 has one meter, M-A1-201. Table 6 takes its readings from the Meter readings screen and redoes "
       "the calculation by hand. Three intervals start on 10/11:")
r.table(
    ["Interval", "Start reading (kWh)", "End reading (kWh)", "Use (kWh)"],
    [
        ["10/11 00:00 → 10/11 08:00", "5985.9", "5991.9", "6.0"],
        ["10/11 08:00 → 10/11 16:00", "5991.9", "6023.0", "31.1"],
        ["10/11 16:00 → 11/11 00:00", "6023.0", "6038.7", "15.7"],
        ["**Total for 10/11**", "", "", "**52.8**"],
    ],
    [5.6, 3.4, 3.4, 3.4], caption="Hand calculation for room A1-201 on 10/11/2026", center_cols=(1, 2, 3))
r.para("Quick check: 6038.7 − 5985.9 = 52.8 kWh, the same as the sum of the three intervals and the figure the app "
       "shows (section VI). Doing the same for the week 08/11 to 14/11 gives 12.8, 34.8, 52.8, 34.9, 33.7, 31.6 and "
       "11.9 kWh, a total of 212.5 kWh.")
r.para("With a threshold of 40 kWh/day for this room, the app uses a strict greater-than comparison: only 10/11 "
       "(52.8 > 40) is marked as over the threshold, by 12.8 kWh. A day whose use equals the threshold is not "
       "counted as over it.")

r.h3("3. Comparing two periods")
r.para("`comparePeriods` takes two `DayRange` values and throws if their lengths differ. The Compare screen only lets "
       "the user pick one shared length and the start day of each period, so the two periods are always the same "
       "length.")
r.formula("Absolute change = B − A;     Change % = (B − A) / A × 100")
r.para("When A = 0 the division is undefined. The function returns `null` for the percentage, and the UI shows a "
       "yellow box saying “Baseline is 0 kWh: the percentage change cannot be computed”, while still showing the "
       "absolute change.")

r.h3("4. Input validation")
r.para("Every form uses `Form` and `TextFormField` with a `validator`. The rules are:")
r.bullet("Reading: required, a number (a decimal comma is accepted), not negative, at most 10,000,000.")
r.bullet("Reading time: both date and time must be picked, and it cannot be in the future.")
r.bullet("Threshold: required, a number greater than 0.")
r.bullet("Meter ID: 3 to 20 letters, digits, “-” or “_”, and not already used. Floor is a whole number from 1 to 50.")
r.bullet("Note: not empty, at most 300 characters.")
r.para("Besides the format checks, before saving a new reading the app runs `analyzeMeter` on the list with that "
       "reading added. If the reading would be flagged, a dialog explains why and lets the user choose “Go back and "
       "fix” or “Save for review”. The database also has a `CHECK (kwh >= 0)` constraint that blocks negative values "
       "if the UI ever lets one through.")

r.h3("5. Saving and restoring state")
r.para("At startup `main()` opens the database, reads SharedPreferences and calls `AppState.load()` before building "
       "the UI. `load()` restores the tab, filters and period, and clamps the saved dates to the range that has data, "
       "so an outdated saved value cannot break the screen. After the first frame, if `ui.openRoom` or "
       "`ui.openFloor` is set, the app opens that detail screen again.")
r.code("""
WidgetsBinding.instance.addPostFrameCallback((_) {
  final s = context.read<AppState>();
  if (s.tab != 0) return;
  if (s.openFloorKey != null) {
    openFloor(context, s.openFloorKey!);
  } else if (s.openRoomKey != null) {
    openRoom(context, s.openRoomKey!);
  }
});
""")

r.h3("6. 3D model")
r.para("Each room is a box. Boxes are laid out by building (x axis) and floor (y axis), with rooms on the same floor "
       "side by side. Every vertex is rotated about the vertical axis by an angle θ (changed by dragging "
       "sideways), tilted by a fixed 0.55 rad and projected orthographically onto the screen. Faces are sorted by "
       "depth and drawn from back to front (the painter's algorithm). Colours go from green (low) through yellow to "
       "red (high), relative to the room that used the most. In B - A mode, red means an increase and blue a "
       "decrease. A tap is matched against the drawn faces in reverse order to find the room, and the app then "
       "shows that room's figures.")

# ---------------- 6. Testing ----------------
r.h2("VI. Testing")
r.h3("1. Test environment")
r.table(
    ["Component", "Details"],
    [
        ["Development machine", "Windows 10 Pro 22H2 (build 19045), 64-bit"],
        ["Tools", "Flutter 3.50.1 (stable channel), Dart 3.14.0, Android SDK 36, JDK 17"],
        ["Test device", "Android Emulator, Medium Phone profile: 1080 × 2400 px, 420 dpi, x86_64"],
        ["Device OS", "Android 17 (API 37), Google Play system image; the app UI is in English (en-GB locale)"],
        ["Automated tests", "`flutter test`: 12 calculation tests, 3 SQLite storage tests (run with sqflite_common_ffi)"],
    ],
    [4.4, 11.4], caption="Test environment")
r.para("`flutter test` on the development machine: 15 of 15 tests pass. They cover sorting and subtracting readings, "
       "flagging decreases and duplicate timestamps, the strict comparison for thresholds, the zero-baseline "
       "comparison, rejection of periods with different lengths, checks on the sample data, and data surviving a "
       "close and reopen of the database.")

# Screenshot sections come from report_shots.write()
import report_shots  # noqa: E402

report_shots.write(r, s)

# ---------------- 7. Conclusion ----------------
r.h2("VII. Conclusion")
r.para("The app covers the requirements of Topic 19: a meter directory, consumption from cumulative readings, flags "
       "for abnormal readings, a dashboard by room and floor that drills down to the raw readings, comparison of two "
       "periods of the same length, thresholds with review notes, saving and restoring state, and the 3D model "
       "extension. The calculation code is kept separate and has automated tests.")
r.para("Limitations we are aware of:")
r.bullet("An interval spanning several days (when readings are missing) is counted entirely towards its start day "
         "instead of being split by time.")
r.bullet("Readings cannot yet be imported in bulk from a CSV file; the sample data is generated in code.")
r.bullet("The 3D model uses a simple orthographic projection, with no perspective and no zoom.")
r.bullet("Testing was done on the Android Emulator only; the iOS version still needs to be built and run on a Mac.")
r.para("Next steps would be CSV import from the meter reading system, splitting long intervals in proportion to time, "
       "and syncing data between the facilities team's devices.")

# ---------------- 8. Contributions ----------------
r.h2("VIII. Division of work")
r.para("The whole group agreed on the contribution shares below.")
r.table(
    ["Full name", "Student ID", "Tasks", "Evidence", "Share"],
    [
        ["Trịnh Trung Kiên", "B23DCPT173",
         "Designed the consumption and flagging rules; wrote `consumption.dart` and `app_state.dart`; wrote the unit "
         "tests; put the report together.",
         "lib/logic, lib/state, test/consumption_test.dart; sections I and V", "40%"],
        ["Đỗ Ngọc Thiện", "B23DCPT297",
         "Designed the SQLite database, generated the sample data, built the Meters screen, the reading and meter "
         "forms, and state saving and restoring.",
         "lib/data, lib/screens/meters_screen.dart, test/database_test.dart; section IV", "30%"],
        ["Nguyễn Hoàng Hải", "B23DCPT109",
         "Built the Overview, detail, Compare, Review and 3D model screens; ran the app on the emulator, took the "
         "screenshots and wrote the testing section.",
         "lib/screens (other files), lib/widgets; sections III and VI", "30%"],
    ],
    [3.2, 2.9, 4.8, 3.7, 1.3], caption="Division of work and contribution shares", size=10.5, center_cols=(1, 4))

r.save(sys.argv[2])
print("saved", sys.argv[2], "figures", r.fig, "tables", r.tab)
