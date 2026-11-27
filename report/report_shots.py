"""Section VI.2 onwards: app screenshots, captions and the test table."""

W2 = 6.0   # width of each image when two sit side by side (cm)
W3 = 4.8   # width when three sit side by side


def write(r, s):
    F = {}

    def fig(key, names, caption, w=W2):
        F[key] = r.figure(None, caption, width_cm=w, images=[s(n) for n in names])

    # ---------- 2. Main flow ----------
    r.h3("2. A successful session")
    r.para("The screenshots below follow the order of the steps, starting from a fresh install with the sample data "
           "just loaded. The left and right images in one figure are two consecutive steps.")
    fig("dash", ["01_dashboard_room", "02_dashboard_floor"],
        "Left: first launch. The dashboard shows 08/11 to 14/11/2026 by room, total 1266.5 kWh; the A2-101 bar is "
        "orange because one of its readings in the period needs review. Right: after choosing “Bldg A1” and “By "
        "floor”, the chart has 3 floor bars and the total is 687.5 kWh.")
    r.para(f"In Figure {F['dash']} it takes two taps to go from the whole campus to the floors of building A1. Tapping "
           "the floor 2 bar opens the floor detail, and from there the user taps room A1-201 (Figure "
           f"{F['dash'] + 1}).")
    fig("floor", ["03_floor_detail", "04_room_detail"],
        "Left: tapping the “A1 F2” bar. The floor 2 detail shows 281.2 kWh, which is exactly 212.5 kWh for A1-201 "
        "plus 68.7 kWh for A1-202. Right: tapping “Room A1-201”. The room detail shows a total of 212.5 kWh and no "
        "daily threshold yet.")
    fig("thr", ["05_thr_invalid", "06_room_threshold"],
        "Left: pressing “Set”, typing “abc” and pressing Save. The field turns red with “Threshold must be a "
        "number” and the dialog stays open. Right: after entering 40 and saving, a dashed threshold line appears, "
        "the 10/11 bar turns red and the 10/11 row says “Over threshold by 12.8 kWh”.")
    fig("day", ["07_day_detail", "11_meter_readings"],
        "Left: tapping the 10/11 bar. The day detail lists the three reading intervals (6.0 + 31.1 + 15.7) and the "
        "total of 52.8 kWh, under a banner saying the day is over the threshold. Right: opening meter M-A1-201 at "
        "the bottom of the room detail shows the raw readings for cross-checking.")
    fig("note", ["08_note_dialog", "09_day_note_saved", "10_room_scrolled"],
        "Left: pressing “Add note” and typing the reason. Middle: after saving, the review note appears on the day "
        "detail. Right: back on the room detail, the 10/11 row shows the note.", w=W3)

    # ---------- 3. Checking a room total ----------
    r.h3("3. Checking a room total against the meter readings")
    r.para(f"The right image of Figure {F['day']} shows the readings of M-A1-201: 5985.9 kWh at 10/11 00:00, 5991.9 kWh "
           "at 10/11 08:00, 6023.0 kWh at 10/11 16:00 and 6038.7 kWh at 11/11 00:00. The line under each reading is "
           "the increase over the previous one as computed by the app: +6.0, +31.1 and +15.7. They add up to "
           "52.8 kWh, the same as the total on the day detail (left image) and the hand calculation in Table 6.")
    r.para("The same works for the whole period 08/11 to 14/11: the room total equals the 00:00 reading on 15/11 minus "
           "the 00:00 reading on 08/11, that is 6150.8 − 5938.3 = 212.5 kWh. This matches the “Period total” in "
           f"Figure {F['floor']} and the A1-201 row on the dashboard.")

    # ---------- 4. Days over threshold ----------
    r.h3("4. Days over the threshold")
    r.para(f"With a threshold of 40 kWh/day for A1-201 (Figure {F['thr']}), only 10/11, with 52.8 kWh, is above it. "
           "The app marks that day in four places: a red bar on the room chart, a red row in the list of days, the "
           "“Days over threshold” figure on the dashboard and the “Over threshold” tab of the Review screen. The "
           f"person in charge opens the day, checks the raw readings and writes down the reason (Figure {F['note']}). "
           "Once a note exists, the matching item on the Review screen gets a green tick.")

    # ---------- 5. Invalid data ----------
    r.h3("5. Handling invalid readings")
    r.para("The sample data contains two faulty readings. The Review screen lists both, each with the valid reading "
           "before it, so the user can see at once why they were excluded.")
    fig("flags", ["12_review_flags", "13_meter_flag"],
        "Left: the “Review” tab lists two abnormal readings: the decrease on M-A1-102 and the duplicate timestamp "
        "on M-A2-101. Right: after adding a note to the first item, a long-press opens the readings of M-A1-102. "
        "The 06/11 08:00 reading is highlighted in orange with “not counted in use” and the note.")
    r.para("Take the M-A1-102 reading at 08:00 on 06/11. The previous valid reading is 4295.9 kWh (00:00 the same "
           "day), but the recorded value is 4197.8 kWh, 98.1 kWh lower. A cumulative meter cannot run backwards, so "
           "the app flags it as “Reading decreased” and does not use it. The next reading, 4307.2 kWh at 16:00, is "
           "compared with 4295.9 kWh, giving an increase of 11.3 kWh (right image of Figure "
           f"{F['flags']}). The use of room A1-102 on 06/11 therefore stays correct: 4311.8 − 4295.9 = 15.9 kWh. "
           "Subtracting consecutive readings without this check would produce an interval of −98.1 kWh followed by "
           "one of +109.4 kWh, which would distort the figures per time slot.")
    r.para("For the duplicate on M-A2-101 at 16:00 on 09/11 (2977.1 and 2982.1 kWh), the app keeps the record that "
           "was entered first and flags the second one. Staff can delete the wrong record by long-pressing it in the "
           "readings list.")
    r.para("The app also stops errors at entry time. Figures "
           f"{F['flags'] + 1} and {F['flags'] + 2} show a new reading being entered for M-A1-102 at 08:00 on 15/11.")
    fig("form", ["14_add_reading_errors", "15_add_reading_decrease"],
        "Left: pressing “Save reading” on an empty form shows “Choose the date and time of the reading” and “Enter "
        "a reading”. Right: with 15/11/2026 08:00 and 4300 entered, saving opens the “Reading decreased” dialog: "
        "4300 is lower than 4409.5 kWh at 15/11/2026 00:00.")
    fig("saved", ["16_add_reading_ok", "17_new_reading_top"],
        "Left: after “Go back and fix”, the value is changed to 4412.6 and saved. The app shows “Reading saved”, the "
        "new reading of 4412.6 kWh sits at the top with +3.1 kWh, and the count goes from 43 to 44 readings. "
        "Right: further down the same list, the faulty 06/11 reading is still flagged and keeps its note.")

    # ---------- Compare & 3D ----------
    r.h3("6. Period comparison and the 3D model")
    fig("cmp", ["18_compare", "19_compare_zero"],
        "Left: the “Compare” tab with the whole campus in scope. Period A (01/11 to 07/11) is 1193.4 kWh, period B "
        "(08/11 to 14/11) is 1266.5 kWh, a change of +73.1 kWh (+6.1 %). Right: with the scope set to Room A2-302 "
        "the baseline is 0 kWh, so a yellow box explains that no percentage can be computed and only the absolute "
        "change of +51.5 kWh is shown.")
    r.para("Checking the percentage in the left image: 73.1 / 1193.4 × 100 = 6.13 %, rounded to 6.1 %. In the right "
           "image, storeroom A2-302 used no electricity in the first week, so all its readings from 01/11 to 08/11 "
           "are equal and period A totals 0.")
    fig("m3d", ["20_model3d", "21_model3d_diff"],
        "Left: the “3D Model” tab. Each block is a room, coloured by its use on day A (03/11/2026); A1-201 is the "
        "reddest. Right: after dragging sideways to rotate and choosing “B - A”, rooms that used more than on day A "
        "are red and rooms that used less are blue.")
    fig("m3d2", ["22_model3d_sheet", "23_review_above"],
        "Left: tapping the A1-201 block shows day A 33.6 kWh, day B (10/11) 52.8 kWh and a difference of "
        "+19.2 kWh (+57.1 %). Right: “Review” → “Over threshold” has one item, A1-201 on 10/11, with its note and "
        "a green tick.")

    # ---------- Restore ----------
    r.h3("7. Restoring data after a restart")
    r.para("To test persistence we changed some options in the UI, opened a detail screen, and then stopped the app "
           "completely with `adb shell am force-stop vn.edu.ptit.campus_energy` (the same as swiping the app away). "
           "We then opened it again from its icon.")
    fig("before", ["24_period_picker", "25_before_restart"],
        "Left: pressing “Change” and picking 09/11 to 12/11/2026. Right: the dashboard before the app is stopped: "
        "a 4-day period, building A1, grouped by floor, total 490.4 kWh.")
    fig("restart", ["26_before_restart_floor", "27_after_restart_floor"],
        "Left: tapping floor 2, then stopping the app on this screen. Right: after relaunch, the floor 2 detail "
        "opens again by itself with the same period 09/11 to 12/11 and a total of 203.7 kWh; room A1-201 still "
        "shows “Threshold 40.0 kWh/day”.")
    fig("after", ["28_after_restart_dashboard", "29_after_restart_review", "30_after_restart_meters"],
        "After relaunch. Left: going back, the dashboard keeps the period, the building A1 filter and the grouping "
        "by floor. Middle: the Review tab still has the note on the faulty reading. Right: the Meters tab counts "
        "518 readings, and the latest reading of M-A1-102 is 4412.6 kWh at 15/11/2026 08:00.", w=W3)

    # ---------- Test table ----------
    r.h3("8. Test table")
    r.para(f"Table {r.tab + 1} summarises the cases run on the emulator.")
    rows = [
        ["First launch", "12 meters and 517 readings loaded; 08/11 to 14/11 total is 1266.5 kWh", "As expected",
         f"Fig. {F['dash']}"],
        ["Filter building A1, group by floor", "3 floor bars, total 687.5 kWh", "Correct", f"Fig. {F['dash']}"],
        ["Tap the floor 2 bar", "Floor detail opens; total = sum of its rooms", "281.2 = 212.5 + 68.7",
         f"Fig. {F['floor']}"],
        ["Threshold “abc”", "Error shown, nothing saved", "“Threshold must be a number”", f"Fig. {F['thr']}"],
        ["Threshold 40 for A1-201", "Only 10/11 is over (52.8 > 40)", "10/11 in red, over by 12.8 kWh",
         f"Fig. {F['thr']}"],
        ["Tap the 10/11 bar", "Raw readings shown, total 52.8", "3 intervals 6.0 + 31.1 + 15.7 = 52.8",
         f"Fig. {F['day']}"],
        ["Note on a day over threshold", "Note saved; Review shows a tick", "Correct",
         f"Fig. {F['note']}, {F['m3d2']}"],
        ["Decreasing reading (M-A1-102, 06/11 08:00)", "Flagged; next interval starts from 4295.9",
         "Flagged; 16:00 adds 11.3 kWh", f"Fig. {F['flags']}"],
        ["Duplicate timestamp (M-A2-101, 09/11 16:00)", "The later record is flagged", "Correct", f"Fig. {F['flags']}"],
        ["Save an empty reading form", "Missing time and reading reported", "Two error messages", f"Fig. {F['form']}"],
        ["Enter 4300 < 4409.5", "Decrease warning before saving", "“Reading decreased” dialog", f"Fig. {F['form']}"],
        ["Change to 4412.6", "Saved, +3.1 kWh", "Saved, 44 readings", f"Fig. {F['saved']}"],
        ["Compare 01/11-07/11 with 08/11-14/11", "+73.1 kWh; +6.1 %", "Correct", f"Fig. {F['cmp']}"],
        ["Compare A2-302 (baseline 0)", "No %, clear message", "Yellow box, +51.5 kWh", f"Fig. {F['cmp']}"],
        ["3D model, tap A1-201", "A 33.6; B 52.8; +19.2 kWh", "Correct", f"Fig. {F['m3d']}, {F['m3d2']}"],
        ["Force-stop and relaunch", "Period, filters, open screen, threshold, notes and new reading kept",
         "Everything restored", f"Fig. {F['restart']}, {F['after']}"],
        ["`flutter test`", "15 tests pass", "15/15 pass", "Section VI.1"],
    ]
    r.table(["No.", "Action / input", "Expected result", "Actual result", "Figure"],
            [[str(i + 1)] + row for i, row in enumerate(rows)],
            [1.2, 4.9, 4.5, 3.7, 1.7], caption="Test cases on the Android Emulator", size=10.5, center_cols=(0, 4))
