// Builds priv/report/reference.docx: pandoc's default reference document restyled after the
// ITU-T Technical Report template (A4, 2 cm margins, Times New Roman 12 pt, black bold
// headings, 6 pt paragraph spacing). Rerun after a pandoc upgrade:
//
//   bun scripts/make-reference-docx.ts
//
// Uses pandoc, unzip and zip via argument arrays (no shell).
import { mkdtempSync, readFileSync, writeFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";

const out = resolve("priv/report/reference.docx");
const work = mkdtempSync(join(tmpdir(), "refdocx-"));
const run = (cmd: string[], cwd = work) => {
  const p = Bun.spawnSync(cmd, { cwd, stderr: "pipe" });
  if (p.exitCode !== 0) throw new Error(`${cmd[0]} failed: ${p.stderr.toString()}`);
};

run(["pandoc", "-o", join(work, "default.docx"), "--print-default-data-file", "reference.docx"]);
run(["unzip", "-q", "default.docx", "-d", "x"]);

const TNR =
  '<w:rFonts w:ascii="Times New Roman" w:hAnsi="Times New Roman" w:eastAsia="SimSun" w:cs="Times New Roman"/>';
// East Asian text needs a CJK font: with Times New Roman there, Word printed Chinese as
// mojibake (judge, 2026-12-02). SimSun is what ITU documents use; Word substitutes a CJK
// font where it is not installed.

// styles.xml
const stylesPath = join(work, "x/word/styles.xml");
let styles = readFileSync(stylesPath, "utf8");
styles = styles.replace(/<w:rFonts [^>]*\/>/g, TNR);
styles = styles.replace(
  /(<w:style [^>]*w:styleId="(Heading\d|Heading\dChar|Title|TitleChar|Subtitle|SubtitleChar)"[^>]*>)([\s\S]*?)(<\/w:style>)/g,
  (_m, open, id, body, close) => {
    body = body.replace(/<w:color [^>]*\/>/g, "").replace(/<w:iCs ?\/>|<w:i ?\/>/g, "");
    if (/^Heading\d/.test(id)) {
      body = body.replace(/<w:sz w:val="\d+" ?\/>/g, '<w:sz w:val="24"/>').replace(/<w:szCs w:val="\d+" ?\/>/g, '<w:szCs w:val="24"/>');
      // rPr children have a schema order: rFonts comes before b.
      if (!/<w:b ?\/>/.test(body)) body = body.replace(/(<w:rFonts [^>]*\/>)/, "$1<w:b/>");
      body = body.replace(/<w:spacing [^>]*\/>/, '<w:spacing w:before="240" w:after="0"/>');
    }
    return open + body + close;
  },
);
styles = styles.replace(
  /(<w:style [^>]*w:styleId="BodyText"[^>]*>[\s\S]*?)<w:spacing [^>]*\/>/,
  '$1<w:spacing w:before="120" w:after="0"/>',
);
styles = styles.replace(/<w:spacing w:after="200" ?\/>/, '<w:spacing w:after="0"/>');
// Notes (pandoc block quotes) as the ITU "Note" style: flush left, 12 pt, 4 pt before.
styles = styles.replace(
  /(<w:style [^>]*w:styleId="BlockText"[^>]*>[\s\S]*?)<w:spacing [^>]*\/>\s*<w:ind [^>]*\/>/,
  '$1<w:spacing w:before="80" w:after="0"/><w:ind w:left="0" w:right="0" w:firstLine="0"/>',
);
// Links blue and underlined, as in ITU documents.
styles = styles.replace(
  /(<w:style [^>]*w:styleId="Hyperlink"[^>]*>[\s\S]*?)<w:color [^>]*\/>/,
  '$1<w:color w:val="0000FF"/><w:u w:val="single"/>',
);
// ITU "Reftext": a bibliography entry, key then a tab to 4 cm, hanging indent.
const reftext =
  '<w:style w:type="paragraph" w:customStyle="1" w:styleId="Reftext"><w:name w:val="Reftext"/>' +
  '<w:basedOn w:val="Normal"/><w:qFormat/><w:pPr><w:tabs><w:tab w:val="left" w:pos="2268"/></w:tabs>' +
  '<w:spacing w:before="120" w:after="0"/><w:ind w:left="2268" w:hanging="2268"/></w:pPr></w:style>';
// ITU "Heading 1 Centered" (the Bibliography: new page, centred, unnumbered) and "enumlev1"
// (a quoted list item: label at the margin, tab to 1.4 cm, hanging indent).
const centred =
  '<w:style w:type="paragraph" w:customStyle="1" w:styleId="Heading1Centered"><w:name w:val="Heading 1 Centered"/>' +
  '<w:basedOn w:val="Heading1"/><w:next w:val="Normal"/><w:qFormat/><w:pPr><w:pageBreakBefore/>' +
  '<w:spacing w:before="360" w:after="120"/><w:jc w:val="center"/><w:outlineLvl w:val="0"/></w:pPr></w:style>';
const enumlev1 =
  '<w:style w:type="paragraph" w:customStyle="1" w:styleId="enumlev1"><w:name w:val="enumlev1"/>' +
  '<w:basedOn w:val="Normal"/><w:qFormat/><w:pPr><w:tabs><w:tab w:val="left" w:pos="794"/></w:tabs>' +
  '<w:spacing w:before="80" w:after="0"/><w:ind w:left="794" w:hanging="794"/></w:pPr></w:style>';
styles = styles.replace("</w:styles>", reftext + centred + enumlev1 + "</w:styles>");
writeFileSync(stylesPath, styles);

// document.xml: A4 page, 2 cm margins
const docPath = join(work, "x/word/document.xml");
let doc = readFileSync(docPath, "utf8");
// pandoc's default sectPr carries no page size or margins, so they are inserted.
const page =
  '<w:pgSz w:w="11906" w:h="16838"/><w:pgMar w:top="1134" w:right="1134" w:bottom="1134" w:left="1134" w:header="567" w:footer="567" w:gutter="0"/>';
doc = doc.replace(/<w:pgSz [^>]*\/>|<w:pgMar [^>]*\/>/g, "");
if (!doc.includes("</w:sectPr>")) throw new Error("reference document has no sectPr");
doc = doc.replace("</w:sectPr>", page + "</w:sectPr>");
// Header: centred page number "– N –" on every page, as the ITU template has.
const header =
  '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>' +
  '<w:hdr xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:p><w:pPr><w:jc w:val="center"/><w:rPr><w:sz w:val="18"/></w:rPr></w:pPr>' +
  '<w:r><w:rPr><w:sz w:val=\"18\"/></w:rPr><w:t xml:space="preserve">– </w:t></w:r><w:r><w:rPr><w:sz w:val=\"18\"/></w:rPr><w:fldChar w:fldCharType="begin"/></w:r>' +
  '<w:r><w:rPr><w:sz w:val=\"18\"/></w:rPr><w:instrText xml:space="preserve"> PAGE </w:instrText></w:r><w:r><w:rPr><w:sz w:val=\"18\"/></w:rPr><w:fldChar w:fldCharType="separate"/></w:r>' +
  '<w:r><w:rPr><w:sz w:val=\"18\"/></w:rPr><w:t>1</w:t></w:r><w:r><w:rPr><w:sz w:val=\"18\"/></w:rPr><w:fldChar w:fldCharType="end"/></w:r><w:r><w:rPr><w:sz w:val=\"18\"/></w:rPr><w:t xml:space="preserve"> –</w:t></w:r></w:p></w:hdr>';
writeFileSync(join(work, "x/word/header1.xml"), header);
const relsPath = join(work, "x/word/_rels/document.xml.rels");
writeFileSync(
  relsPath,
  readFileSync(relsPath, "utf8").replace(
    "</Relationships>",
    '<Relationship Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/header" Id="rIdHdr1" Target="header1.xml" /></Relationships>',
  ),
);
const ctPath = join(work, "x/[Content_Types].xml");
writeFileSync(
  ctPath,
  readFileSync(ctPath, "utf8").replace(
    "</Types>",
    '<Override PartName="/word/header1.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.header+xml" /></Types>',
  ),
);
doc = doc.replace(
  "<w:sectPr>",
  '<w:sectPr xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><w:headerReference w:type="default" r:id="rIdHdr1"/>',
);
writeFileSync(docPath, doc);

rmSync(out, { force: true });
run(["zip", "-q", "-X", "-r", out, "."], join(work, "x"));
rmSync(work, { recursive: true, force: true });
console.log(`wrote ${out}`);
