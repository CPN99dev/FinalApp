"""Draws the navigation and data model diagrams for the report."""
import sys

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import FancyArrowPatch, FancyBboxPatch

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
plt.rcParams["font.family"] = "Times New Roman"


def box(ax, x, y, w, h, text, fc="#E3F2EF", ec="#00796B", bold=False, size=10.5):
    ax.add_patch(FancyBboxPatch((x - w / 2, y - h / 2), w, h, boxstyle="round,pad=0.02,rounding_size=0.08",
                                fc=fc, ec=ec, lw=1.3))
    ax.text(x, y, text, ha="center", va="center", fontsize=size, fontweight="bold" if bold else "normal")


def arrow(ax, a, b, label=None, rad=0.0, off=(0, 0)):
    ax.add_patch(FancyArrowPatch(a, b, arrowstyle="-|>", mutation_scale=12, lw=1.1, color="#37474F",
                                 connectionstyle=f"arc3,rad={rad}"))
    if label:
        ax.text((a[0] + b[0]) / 2 + off[0], (a[1] + b[1]) / 2 + off[1], label, fontsize=8.5,
                ha="center", va="center", color="#37474F", style="italic",
                bbox=dict(fc="white", ec="none", pad=0.5))


def navigation():
    fig, ax = plt.subplots(figsize=(10, 6.4), dpi=200)
    ax.set_xlim(0, 10)
    ax.set_ylim(0, 6.4)
    ax.axis("off")
    # bottom navigation bar
    box(ax, 5, 6.0, 9.6, 0.5, "Bottom NavigationBar: 5 tabs, the selected tab is saved",
        fc="#00796B", ec="#00796B", size=10.5)
    ax.texts[-1].set_color("white")
    tabs = [(1.0, "Overview"), (3.0, "Compare"), (5.0, "Review"), (7.0, "Meters"), (9.0, "3D Model")]
    for x, t in tabs:
        box(ax, x, 5.0, 1.7, 0.6, t, bold=True)
        arrow(ax, (x, 5.75), (x, 5.32))
    box(ax, 1.0, 3.7, 1.8, 0.75, "Floor detail")
    box(ax, 3.0, 3.7, 1.8, 0.75, "Room detail\n(set threshold)")
    box(ax, 3.0, 2.3, 1.8, 0.75, "Day detail\n(review note)")
    box(ax, 6.6, 3.7, 1.7, 0.75, "Meter\nreadings")
    box(ax, 6.6, 2.3, 1.7, 0.75, "Add reading\n(validated form)")
    box(ax, 8.4, 2.3, 1.5, 0.75, "Add meter")
    box(ax, 9.0, 3.7, 1.6, 0.75, "Room figures\n(bottom sheet)", fc="#FFF3E0", ec="#EF6C00")

    arrow(ax, (1.0, 4.68), (1.0, 4.09), "tap floor bar", off=(0.0, 0))
    arrow(ax, (1.5, 4.7), (2.6, 4.09), "tap room bar", off=(0.3, 0.1))
    arrow(ax, (1.9, 3.7), (2.08, 3.7))
    arrow(ax, (3.0, 3.31), (3.0, 2.69), "tap day bar", off=(-0.55, 0))
    arrow(ax, (4.9, 4.68), (3.92, 2.5), "day over threshold", off=(0.05, -0.55))
    arrow(ax, (3.92, 3.5), (5.74, 3.5), "room's meter", off=(0.25, -0.17))
    arrow(ax, (5.4, 4.68), (6.0, 4.09), "long-press", off=(0.35, 0.08))
    arrow(ax, (7.0, 4.68), (6.8, 4.09))
    arrow(ax, (6.6, 3.31), (6.6, 2.69), "Add reading", off=(-0.62, 0))
    arrow(ax, (7.35, 4.68), (8.2, 2.69), "Add meter", off=(0.05, -0.3))
    arrow(ax, (9.0, 4.68), (9.0, 4.09), "tap a block", off=(0.45, 0))
    ax.text(9.0, 3.05, "→ Room detail", ha="center", fontsize=8.5, style="italic", color="#37474F")

    ax.text(5, 0.95, "On relaunch the app restores the tab, building filter, grouping (room/floor), period\n"
                     "and the room or floor detail screen that was open (SharedPreferences).",
            ha="center", va="center", fontsize=10, style="italic",
            bbox=dict(fc="#F5F5F5", ec="#9E9E9E", boxstyle="round,pad=0.4"))
    fig.savefig(f"{OUT}/navigation.png", bbox_inches="tight")


def erd():
    fig, ax = plt.subplots(figsize=(10, 4.6), dpi=200)
    ax.set_xlim(0, 10)
    ax.set_ylim(0, 4.6)
    ax.axis("off")

    def table(x, y, title, cols, w=2.9):
        h = 0.36
        ax.add_patch(plt.Rectangle((x, y), w, h, fc="#00796B", ec="#004D40"))
        ax.text(x + w / 2, y + h / 2, title, ha="center", va="center", color="white", fontsize=11, fontweight="bold")
        for i, c in enumerate(cols):
            yy = y - (i + 1) * h
            ax.add_patch(plt.Rectangle((x, yy), w, h, fc="white", ec="#004D40"))
            ax.text(x + 0.1, yy + h / 2, c, ha="left", va="center", fontsize=9.5)
        return y - len(cols) * h

    table(0.2, 4.1, "meters", ["PK meter_id TEXT", "building TEXT", "floor INTEGER", "room TEXT"])
    table(3.6, 4.1, "readings", ["PK id INTEGER (autoincrement)", "FK meter_id TEXT", "ts TEXT (yyyy-MM-ddTHH:mm)",
                                 "kwh REAL  CHECK kwh >= 0"])
    table(7.0, 4.1, "thresholds", ["PK room_key TEXT (A1|2|201)", "daily_kwh REAL  CHECK > 0"])
    table(7.0, 2.4, "notes", ["PK id INTEGER", "target_type: day | reading", "target_key TEXT",
                              "note TEXT", "updated_at TEXT", "UNIQUE(target_type, target_key)"])
    arrow(ax, (3.1, 3.38), (3.6, 3.38))
    ax.text(3.35, 3.55, "1 : n", ha="center", fontsize=9)
    ax.text(1.65, 1.6, "room_key = building|floor|room\n(shared by thresholds and notes)",
            ha="center", fontsize=9.5, style="italic")
    ax.text(5.05, 1.6, "SharedPreferences (not a table):\nui.tab, ui.building, ui.groupBy,\n"
                       "ui.periodStart/End, ui.openRoom/Floor,\ncmp.*, m3d.*",
            ha="center", fontsize=9.5, bbox=dict(fc="#FFF8E1", ec="#F9A825", boxstyle="round,pad=0.4"))
    fig.savefig(f"{OUT}/datamodel.png", bbox_inches="tight")


navigation()
erd()
print("ok")
