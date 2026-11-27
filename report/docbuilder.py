"""Builds the .docx report from the group template: keeps the cover, styles and TOC, replaces the body."""
import copy
import re

import docx
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH, WD_BREAK, WD_COLOR_INDEX
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Pt, RGBColor

FONT = "Times New Roman"


class Report:
    def __init__(self, template):
        self.d = docx.Document(template)
        self.body = self.d.element.body
        self.fig = 0
        self.tab = 0
        self._strip_content()

    # ---------- chuẩn bị template ----------
    def _strip_content(self):
        kids = list(self.body.iterchildren())
        # 0..22 bìa, 23 "MỤC LỤC", 24 sdt mục lục, 25 ngắt trang; phần sau là nội dung cũ.
        last_sect = kids[-1]
        for el in kids[25:-1]:
            self.body.remove(el)
        # bỏ các mục cũ trong mục lục, Word sẽ cập nhật lại
        sdt = kids[24]
        content = sdt.find(qn("w:sdtContent"))
        paras = content.findall(qn("w:p"))
        # giữ đoạn đầu (chứa fldChar begin + instrText) và đoạn cuối (fldChar end)
        for p in paras[1:-1]:
            content.remove(p)
        self.sect = last_sect
        self._add_page_numbers()

    def _add_page_numbers(self):
        self.d.sections[0].different_first_page_header_footer = True
        sec = self.d.sections[-1]
        footer = sec.footer
        footer.is_linked_to_previous = False
        p = footer.paragraphs[0]
        p.alignment = WD_ALIGN_PARAGRAPH.CENTER
        for t, txt in (("begin", None), (None, " PAGE "), ("end", None)):
            r = p.add_run()
            r.font.name = FONT
            r.font.size = Pt(12)
            if t:
                fc = OxmlElement("w:fldChar")
                fc.set(qn("w:fldCharType"), t)
                r._r.append(fc)
            else:
                it = OxmlElement("w:instrText")
                it.set(qn("xml:space"), "preserve")
                it.text = txt
                r._r.append(it)

    def set_cover(self, index, text, highlight=False, run=None):
        """Replace a cover paragraph's text, keeping the format of its first non-empty run.
        With run=k, only run k is replaced and the other runs stay as they are."""
        p = self.d.paragraphs[index]
        runs = p.runs
        if run is not None:
            runs[run].text = text
            return
        first = next((r for r in runs if r.text.strip()), runs[0])
        for r in runs:
            r.text = text if r is first else ""
        if highlight:
            first.font.highlight_color = WD_COLOR_INDEX.YELLOW

    def set_language(self, tag="en-US"):
        """Proofing language for the whole document (template default is Vietnamese)."""
        styles = self.d.styles.element
        rpr = styles.find(qn("w:docDefaults")).find(qn("w:rPrDefault")).find(qn("w:rPr"))
        lang = rpr.find(qn("w:lang"))
        if lang is None:
            lang = OxmlElement("w:lang")
            rpr.append(lang)
        for a in ("w:val", "w:eastAsia", "w:bidi"):
            lang.set(qn(a), tag)
        for el in self.d.element.body.iter(qn("w:lang")):
            for a in ("w:val", "w:eastAsia", "w:bidi"):
                if el.get(qn(a)) is not None:
                    el.set(qn(a), tag)

    # ---------- nội dung ----------
    def _p(self, style=None):
        p = self.d.add_paragraph(style=style)
        # add_paragraph chèn trước sectPr cuối nên thứ tự đúng
        return p

    @staticmethod
    def _font(run, size=13, bold=None, italic=None, color=None, mono=False):
        f = run.font
        name = "Consolas" if mono else FONT
        f.name = name
        run._r.get_or_add_rPr().get_or_add_rFonts().set(qn("w:eastAsia"), name)
        run._r.get_or_add_rPr().get_or_add_rFonts().set(qn("w:cs"), name)
        f.size = Pt(size)
        if bold is not None:
            f.bold = bold
        if italic is not None:
            f.italic = italic
        if color:
            f.color.rgb = RGBColor.from_string(color)

    @staticmethod
    def _fmt(p, before=10, after=0, line=1.15, align=WD_ALIGN_PARAGRAPH.JUSTIFY, left=None, first=None):
        pf = p.paragraph_format
        pf.space_before = Pt(before)
        pf.space_after = Pt(after)
        pf.line_spacing = line
        if align is not None:
            p.alignment = align
        if left is not None:
            pf.left_indent = Cm(left)
        if first is not None:
            pf.first_line_indent = Cm(first)

    def _rich(self, p, text, size=13, italic=None):
        """**đậm** và `mã` trong văn bản."""
        for part in re.split(r"(\*\*[^*]+\*\*|`[^`]+`)", text):
            if not part:
                continue
            if part.startswith("**"):
                self._font(p.add_run(part[2:-2]), size, bold=True, italic=italic)
            elif part.startswith("`"):
                self._font(p.add_run(part[1:-1]), size - 1, mono=True)
            else:
                self._font(p.add_run(part), size, italic=italic)

    def page_break(self):
        p = self._p()
        p.add_run().add_break(WD_BREAK.PAGE)

    def h1(self, text):
        p = self._p("Heading 1")
        self._font(p.add_run(text), 15, bold=True, color="000000")
        self._fmt(p, before=12, after=6, align=WD_ALIGN_PARAGRAPH.CENTER)
        p.paragraph_format.keep_with_next = True

    def h2(self, text):
        p = self._p("Heading 2")
        self._font(p.add_run(text), 15, bold=True, color="000000")
        self._fmt(p, before=12, after=4)
        p.paragraph_format.keep_with_next = True

    def h3(self, text):
        p = self._p("Heading 3")
        self._font(p.add_run(text), 14, bold=True, color="000000")
        self._fmt(p, before=10, after=2)
        p.paragraph_format.keep_with_next = True

    def para(self, text, italic=None, indent=True):
        p = self._p()
        self._rich(p, text, italic=italic)
        self._fmt(p, first=1.0 if indent else None)
        return p

    def bullet(self, text, level=0):
        p = self._p()
        left = 1.0 + 0.75 * level
        self._fmt(p, before=4, left=left, first=-0.5)
        self._font(p.add_run(("-" if level == 0 else "+") + "\t"), 13)
        self._rich(p, text)
        tabs = p.paragraph_format.tab_stops
        tabs.add_tab_stop(Cm(left))
        return p

    def formula(self, text):
        p = self._p()
        self._fmt(p, before=6, align=WD_ALIGN_PARAGRAPH.CENTER)
        self._rich(p, text, italic=True)

    def code(self, text):
        """Khối mã trong một bảng 1 ô có nền xám."""
        t = self.d.add_table(rows=1, cols=1)
        t.alignment = WD_TABLE_ALIGNMENT.CENTER
        cell = t.cell(0, 0)
        self._shade(cell, "F2F2F2")
        self._borders(t, "BFBFBF")
        cell.paragraphs[0].text = ""
        first = True
        for line in text.strip("\n").split("\n"):
            p = cell.paragraphs[0] if first else cell.add_paragraph()
            first = False
            self._fmt(p, before=0, line=1.0, align=WD_ALIGN_PARAGRAPH.LEFT)
            self._font(p.add_run(line), 9.5, mono=True)
        self._spacer()

    def _spacer(self, pt=4):
        p = self._p()
        self._fmt(p, before=0, after=0, line=1.0)
        p.paragraph_format.space_after = Pt(pt)
        r = p.add_run()
        r.font.size = Pt(4)

    def figure(self, path, caption, width_cm=6.5, images=None):
        """Một hình hoặc nhiều ảnh màn hình đặt cạnh nhau (images=[path,...])."""
        imgs = images or [path]
        p = self._p()
        self._fmt(p, before=8, align=WD_ALIGN_PARAGRAPH.CENTER)
        p.paragraph_format.keep_with_next = True
        for i, im in enumerate(imgs):
            if i:
                p.add_run("   ")
            p.add_run().add_picture(im, width=Cm(width_cm))
        self.fig += 1
        c = self._p()
        self._fmt(c, before=4, after=6, align=WD_ALIGN_PARAGRAPH.CENTER)
        self._font(c.add_run(f"Figure {self.fig}. "), 12, bold=True, italic=True)
        self._rich(c, caption, size=12, italic=True)
        return self.fig

    def table(self, header, rows, widths_cm, caption=None, size=11, center_cols=()):
        if caption:
            self.tab += 1
            c = self._p()
            self._fmt(c, before=8, after=4, align=WD_ALIGN_PARAGRAPH.CENTER)
            c.paragraph_format.keep_with_next = True
            self._font(c.add_run(f"Table {self.tab}. "), 12, bold=True, italic=True)
            self._font(c.add_run(caption), 12, italic=True)
        t = self.d.add_table(rows=1 + len(rows), cols=len(header))
        t.alignment = WD_TABLE_ALIGNMENT.CENTER
        t.autofit = False
        self._borders(t, "000000")
        for ri, row in enumerate([header] + rows):
            for ci, val in enumerate(row):
                cell = t.cell(ri, ci)
                cell.width = Cm(widths_cm[ci])
                cell.paragraphs[0].text = ""
                lines = str(val).split("\n")
                for li, line in enumerate(lines):
                    p = cell.paragraphs[0] if li == 0 else cell.add_paragraph()
                    self._fmt(p, before=1, after=1, line=1.0,
                              align=WD_ALIGN_PARAGRAPH.CENTER if (ri == 0 or ci in center_cols) else WD_ALIGN_PARAGRAPH.LEFT)
                    if ri == 0:
                        self._font(p.add_run(line), size, bold=True)
                    else:
                        self._rich(p, line, size=size)
                if ri == 0:
                    self._shade(cell, "D9E2F3")
        # lặp lại dòng tiêu đề khi bảng sang trang
        trPr = t.rows[0]._tr.get_or_add_trPr()
        h = OxmlElement("w:tblHeader")
        h.set(qn("w:val"), "true")
        trPr.append(h)
        self._spacer()
        return t

    @staticmethod
    def _shade(cell, fill):
        tcPr = cell._tc.get_or_add_tcPr()
        shd = OxmlElement("w:shd")
        shd.set(qn("w:val"), "clear")
        shd.set(qn("w:color"), "auto")
        shd.set(qn("w:fill"), fill)
        tcPr.append(shd)

    @staticmethod
    def _borders(table, color):
        tblPr = table._tbl.tblPr
        b = OxmlElement("w:tblBorders")
        for side in ("top", "left", "bottom", "right", "insideH", "insideV"):
            e = OxmlElement(f"w:{side}")
            e.set(qn("w:val"), "single")
            e.set(qn("w:sz"), "4")
            e.set(qn("w:space"), "0")
            e.set(qn("w:color"), color)
            b.append(e)
        tblPr.append(b)

    def save(self, path):
        self.d.save(path)
