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
  '<w:rFonts w:ascii="Times New Roman" w:hAnsi="Times New Roman" w:eastAsia="Times New Roman" w:cs="Times New Roman"/>';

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
// ITU "Reftext": a bibliography entry, key then a tab to 4 cm, hanging indent.
const reftext =
  '<w:style w:type="paragraph" w:customStyle="1" w:styleId="Reftext"><w:name w:val="Reftext"/>' +
  '<w:basedOn w:val="Normal"/><w:qFormat/><w:pPr><w:tabs><w:tab w:val="left" w:pos="2268"/></w:tabs>' +
  '<w:spacing w:before="120" w:after="0"/><w:ind w:left="2268" w:hanging="2268"/></w:pPr></w:style>';
styles = styles.replace("</w:styles>", reftext + "</w:styles>");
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
writeFileSync(docPath, doc);

rmSync(out, { force: true });
run(["zip", "-q", "-X", "-r", out, "."], join(work, "x"));
rmSync(work, { recursive: true, force: true });
console.log(`wrote ${out}`);
