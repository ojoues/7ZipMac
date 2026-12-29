#!/usr/bin/env python3
"""Generate Finder Quick Action / Service workflows for 7-Zip into ~/Library/Services.
Each workflow is a .workflow bundle with one Run Shell Script action whose
input (Finder-selected files) is passed as arguments ($@).
Template document.wflow structure is copied from Apple's own Show Map service.
"""
import plistlib, os, sys, uuid, copy, shutil

DEST = os.path.expanduser(sys.argv[1] if len(sys.argv) > 1 else "~/Library/Services")
TEMPLATE = "/System/Library/Services/Show Map.workflow/Contents/Resources/document.wflow"

FIND7Z = r'''
SEVENZ=""
for c in /opt/homebrew/bin/7z /usr/local/bin/7z /opt/local/bin/7z; do
  if [ -x "$c" ]; then SEVENZ="$c"; break; fi
done
if [ -z "$SEVENZ" ]; then echo "7z nao encontrado. Instale com: brew install p7zip"; exit 1; fi
'''

IS_ARCHIVE = r'''
is_archive() {
  case "$(printf %s "$1" | tr '[:upper:]' '[:lower:]')" in
    *.7z|*.zip|*.tar|*.gz|*.tgz|*.bz2|*.tbz2|*.xz|*.txz|*.wim|*.rar|*.cab|*.arj|*.lzh) return 0;;
    *) return 1;;
  esac
}
'''

def stem_of(p):
    return r'''
d=$(dirname "$1"); n=$(basename "$1")
case "$n" in *.*) stem=${n%.*};; *) stem="$n";; esac
'''.strip()

# Compression services also accept folders (public.directory) — with only
# public.data, Finder hides them entirely when a folder is selected.
FILE_OR_FOLDER = ["public.data", "public.directory"]

SCRIPTS = {
    "7-Zip: Adicionar ao Arquivo...": (
        FILE_OR_FOLDER,
        '/usr/bin/open -n -a "/Applications/7-Zip.app" --args --quick-add "$@"\n'),
    # Quick ops run inside the app (-n = new instance so --args are honoured even if
    # the app is already running) so the progress window shows elapsed/ETA/pause/cancel.
    "7-Zip: Comprimir para .7z": (
        FILE_OR_FOLDER,
        '/usr/bin/open -n -a "/Applications/7-Zip.app" --args --quick-compress=7z "$@"\n'),
    "7-Zip: Comprimir para .zip": (
        FILE_OR_FOLDER,
        '/usr/bin/open -n -a "/Applications/7-Zip.app" --args --quick-compress=zip "$@"\n'),
    "7-Zip: Extrair Aqui": (
        "public.data",
        '/usr/bin/open -n -a "/Applications/7-Zip.app" --args --quick-extract "$@"\n'),
    "7-Zip: Extrair para Pasta": (
        "public.data",
        '/usr/bin/open -n -a "/Applications/7-Zip.app" --args --quick-extract-folder "$@"\n'),
    "7-Zip: Testar Arquivo": (
        "public.data",
        '/usr/bin/open -n -a "/Applications/7-Zip.app" --args --quick-test "$@"\n'),
}

def make_workflow(name, uti, script):
    bundle = os.path.join(DEST, name + ".workflow")
    contents = os.path.join(bundle, "Contents")
    resources = os.path.join(contents, "Resources")
    shutil.rmtree(bundle, ignore_errors=True)
    os.makedirs(resources)

    info = {
        "CFBundleDevelopmentRegion": "pt-BR",
        "CFBundleIdentifier": "com.local.7zipmac.service." + name.lower().replace(" ", "").replace(":", "").replace(".", ""),
        "CFBundleName": name,
        "CFBundleShortVersionString": "1.0",
        "CFBundlePackageType": "BNDL",
        "NSServices": [{
            "NSMenuItem": {"default": name},
            "NSMessage": "runWorkflowAsService",
            "NSRequiredContext": {"NSApplicationIdentifier": "com.apple.finder"},
            "NSSendFileTypes": uti if isinstance(uti, list) else [uti],
        }],
    }
    with open(os.path.join(contents, "Info.plist"), "wb") as f:
        plistlib.dump(info, f)

    with open(TEMPLATE, "rb") as f:
        doc = plistlib.load(f)
    action = doc["actions"][0]["action"]
    action["ActionParameters"]["COMMAND_STRING"] = script
    action["ActionParameters"]["inputMethod"] = 1  # pass input as arguments ($@)
    action["ActionParameters"]["shell"] = "/bin/zsh"
    action["AMAccepts"] = {"Container": "List", "Optional": True,
                           "Types": ["com.apple.cocoa.path"]}
    action["InputUUID"] = str(uuid.uuid4()).upper()
    action["OutputUUID"] = str(uuid.uuid4()).upper()
    action["UUID"] = str(uuid.uuid4()).upper()
    doc["workflowMetaData"] = {
        "serviceApplicationBundleID": "com.apple.finder",
        "serviceApplicationPath": "/System/Library/CoreServices/Finder.app",
        "serviceInputTypeIdentifier": "com.apple.Automator.fileSystemObject",
        "serviceOutputTypeIdentifier": "com.apple.Automator.nothing",
        "workflowTypeIdentifier": "com.apple.Automator.servicesMenu",
    }
    with open(os.path.join(resources, "document.wflow"), "wb") as f:
        plistlib.dump(doc, f)
    print("created", bundle)
    return bundle

os.makedirs(DEST, exist_ok=True)
import glob
for old in glob.glob(os.path.join(DEST, "7-Zip*.workflow")):
    shutil.rmtree(old, ignore_errors=True)
made = []
for name, (uti, script) in SCRIPTS.items():
    made.append(make_workflow(name, uti, script))
print("OK", len(made), "workflows in", DEST)
