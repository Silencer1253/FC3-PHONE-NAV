"""Assemble SU25A_PHONE_v{VERSION}_Release (+ zip) in build/ from src/, pkg/ and
third_party/. Line endings / BOMs follow the F-15C DL package.
usage: python3 build.py   (needs the "markdown" package: pip install markdown)"""
import hashlib, json, os, shutil, sys, zipfile
import markdown

VERSION = "1.3.0"
NAME = f"SU25A_PHONE_v{VERSION}_Release"
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = f"{HERE}/src"
PKG = f"{HERE}/pkg"
THIRD = f"{HERE}/third_party/quaggles"
OUT = f"{HERE}/build/{NAME}"
ZIP = f"{HERE}/build/{NAME}.zip"


def crlf(text):
    return text.replace("\r\n", "\n").replace("\n", "\r\n")


def put(rel, data):
    path = os.path.join(OUT, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(data)


def text_file(rel, text, bom=False, eol="crlf", ascii_only=False):
    if eol == "crlf":
        text = crlf(text)
    data = text.encode("ascii" if ascii_only else "utf-8")
    if bom:
        data = b"\xef\xbb\xbf" + data
    put(rel, data)


shutil.rmtree(f"{HERE}/build", ignore_errors=True)
os.makedirs(OUT)

# Runtime Lua and input tables: ASCII + CRLF; textures (TGA, DDS) and the model (EDM) byte for byte.
for root, _, files in os.walk(f"{SRC}/SavedGames"):
    for name in sorted(files):
        if name == "su25phone_glass.tga":  # legacy baked reflection
            continue
        src = os.path.join(root, name)
        rel = os.path.relpath(src, SRC)
        if name.lower().endswith((".tga", ".dds", ".edm")):
            with open(src, "rb") as f:
                put(rel, f.read())
            continue
        with open(src, encoding="ascii") as f:
            text_file(rel, f.read(), ascii_only=True)

# Third-party dependency, unmodified (byte-identical to the copy in F-15C DL 1.0.0).
for rel, name in (("DCSWorld/Scripts/Hooks/QuagglesInputCommandInjector.lua", "QuagglesInputCommandInjector.lua"),
                  ("THIRD_PARTY/Quaggles-LICENSE.txt", "LICENSE")):
    with open(f"{THIRD}/{name}", "rb") as f:
        put(rel, f.read())
with open(f"{PKG}/THIRD_PARTY/说明.md", encoding="utf-8") as f:
    text_file("THIRD_PARTY/说明.md", f.read())

# Installers.
for name in ("Install.cmd", "Uninstall.cmd", "Check_Update.cmd"):
    with open(f"{PKG}/{name}", encoding="ascii") as f:
        text_file(name, f.read(), ascii_only=True)
for name in ("Install.ps1", "Uninstall.ps1", "Check_Update.ps1", "PackageTools.ps1"):
    with open(f"{PKG}/{name}", encoding="utf-8") as f:
        text_file(name, f.read(), bom=True)

# Docs and preview pictures.
with open(f"{HERE}/CHANGELOG.md", encoding="utf-8") as f:
    text_file("CHANGELOG.md", f.read())
for name in sorted(os.listdir(f"{HERE}/docs")):
    if name.endswith((".png", ".jpg")):
        with open(f"{HERE}/docs/{name}", "rb") as f:
            put(f"Preview/{name}", f.read())
with open(f"{PKG}/README_FIRST.txt", encoding="utf-8") as f:
    text_file("README_FIRST.txt", f.read(), bom=True)
with open(f"{PKG}/VERSION.txt", encoding="ascii") as f:
    text_file("VERSION.txt", f.read(), ascii_only=True)
with open(f"{PKG}/PACKAGE_CHECKS.txt", encoding="utf-8") as f:
    text_file("PACKAGE_CHECKS.txt", f.read(), bom=True)
STYLE = ('body{max-width:980px;margin:36px auto;padding:0 24px;font:16px/1.75 FONT;color:#17252c}'
         'h1,h2{line-height:1.4}h2{margin-top:36px;border-bottom:1px solid #ccd8df}table{width:100%;border-collapse:collapse}'
         'td,th{border:1px solid #ccd8df;padding:8px;vertical-align:top;text-align:left}th{background:#edf4f6}'
         'code,pre{background:#f1f4f6;border-radius:4px}code{padding:2px 4px}pre{padding:16px;overflow:auto}a{color:#086a9b}img{max-width:100%;max-height:680px}'
         '@media print{body{font-size:11pt;margin:0}h2{break-after:avoid}pre,table{break-inside:avoid}}')
# A list right after a text line needs a blank line for Markdown (HTML only).
def lists(text):
    out, fence = [], False
    for line in text.split("\n"):
        if line.startswith("```"):
            fence = not fence
        item = __import__("re").match(r"^(- |\d+\. )", line)
        prev = out[-1] if out else ""
        if not fence and item and prev.strip() and not __import__("re").match(r"^(- |\d+\. |\s)", prev):
            out.append("")
        out.append(line)
    return "\n".join(out)
# Player guides: the same Markdown shipped as .md, .txt (BOM, for Notepad) and .html.
for stem, lang, title, font in (("安装使用说明", "zh-CN", "FC3 手机导航 安装使用说明", '"Microsoft YaHei",sans-serif'),
                                ("User_Guide", "en", "FC3 Phone Nav User Guide", '"Segoe UI",Arial,sans-serif')):
    with open(f"{PKG}/{stem}.md", encoding="utf-8") as f:
        md = f.read().replace("](../docs/", "](Preview/")
    text_file(f"{stem}.md", md)
    text_file(f"{stem}.txt", md, bom=True)
    # sane_lists keeps a numbered list's first number (steps 3-4 after a table stay 3-4).
    body = markdown.markdown(lists(md), extensions=["tables", "fenced_code", "sane_lists"])
    html = (f'<!doctype html><html lang="{lang}"><meta charset="utf-8"><title>{title}</title>'
            f'<style>{STYLE.replace("FONT", font)}</style><body>{body}</body></html>\n')
    text_file(f"{stem}.html", html, eol="lf")

# Manifest. Preview pictures are documentation only (never installed) and are
# left out of the hashed list: copy and download tools may add metadata chunks
# to image files, which must not make the installer's integrity check fail.
entries, previews = [], []
for root, _, files in os.walk(OUT):
    for name in files:
        path = os.path.join(root, name)
        rel = os.path.relpath(path, OUT).replace(os.sep, "/")
        if rel.startswith("Preview/"):
            previews.append(rel)
            continue
        with open(path, "rb") as f:
            data = f.read()
        entries.append({"path": rel, "sha256": hashlib.sha256(data).hexdigest(), "bytes": len(data)})
entries.sort(key=lambda e: e["path"].encode("utf-8"))
previews.sort()
runtime = sum(1 for e in entries if e["path"].startswith(("SavedGames/Mods/", "SavedGames/Scripts/")) and e["path"].endswith(".lua"))
textures = sum(1 for e in entries if e["path"].endswith((".tga", ".dds")))
models = sum(1 for e in entries if e["path"].endswith(".edm"))
inputs = sum(1 for e in entries if e["path"].startswith("SavedGames/InputCommands/"))
manifest = {"name": "FC3 Phone Nav", "version": VERSION, "date": "2026-12-31", "runtime_lua_files": runtime,
            "texture_files": textures, "model_files": models, "input_files": inputs, "files": entries, "previews": previews,
            "installer_revision": 1}
put("package-manifest.json", json.dumps(manifest, ensure_ascii=False, indent=2).encode("utf-8"))

# Zip (UTF-8 names, folder at the top level like the F-15C DL package).
with zipfile.ZipFile(ZIP, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    for root, dirs, files in os.walk(OUT):
        dirs.sort()
        for name in sorted(files):
            path = os.path.join(root, name)
            arc = os.path.join(NAME, os.path.relpath(path, OUT)).replace(os.sep, "/")
            z.write(path, arc)
print(f"{len(entries)} files (+{len(previews)} previews), {runtime} runtime Lua, {textures} textures, {models} models, {inputs} input tables -> {ZIP} ({os.path.getsize(ZIP)} bytes)")
