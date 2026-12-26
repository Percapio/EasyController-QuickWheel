"""Patch 01's harness (Architecture/20261214-Patch01.md section 9.1).

Sessions:
  premises        the premises of Architecture/PROJECT.md, read from the UI export
  patch01         every check, against the installed EasyController's wheel files
  patch01-pinned  every check, against the pinned copy the plan cites

Each check runs in a fresh Lua 5.1 runtime (lupa.lua51): fakes.lua, testsPatch01.lua,
the sources, then Harness.RunCheck(id).

Usage: python Tools/harness/run.py [session ...] [--only ID ...] [--export DIR] [--quiet]
Exit code 1 when anything fails.
"""
import argparse
import pathlib
import re
import sys

from lupa.lua51 import LuaRuntime

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parents[1]
TOC = ROOT / "EasyController - Quick Wheel.toc"
EC_INSTALLED = ROOT.parent / "EasyController"
EC_PINNED = ROOT / "Reference" / "EasyController-1.28.4"
EXPORT_DEFAULT = ROOT.parents[2] / "BlizzardInterfaceCode" / "Interface" / "AddOns"

LUA_SESSIONS = {
    "patch01": EC_INSTALLED,
    "patch01-pinned": EC_PINNED,
}
SESSIONS = ["premises", *LUA_SESSIONS]

# The files EasyController's wheel is made of, in its TOC's order. The first is in every
# version; 1.29.0 added the other two, so the pinned 1.28.4 has neither.
EC_WHEEL_FILES = ["ConsumableWheel.lua", "WheelTabs.lua", "WheelLooks.lua"]


def read(path):
    return pathlib.Path(path).read_text(encoding="utf-8")


def companion_files():
    """The Lua files the TOC lists, in its order."""
    names = []
    for line in read(TOC).splitlines():
        line = line.strip()
        if line and not line.startswith("#") and line.endswith(".lua"):
            names.append(line)
    return names


# premises ---------------------------------------------------------------------

def after(text, first, second, window=None):
    """`second` occurs after `first` (within `window` lines when given)."""
    start = text.find(first)
    if start < 0:
        return False
    rest = text[start + len(first):]
    if window is not None:
        rest = "\n".join(rest.split("\n")[:window + 1])
    return second in rest


def entry_block(text, name):
    """The lines of one API documentation entry, from its Name line to its closing brace."""
    lines = text.split("\n")
    for index, line in enumerate(lines):
        if line.strip() == f'Name = "{name}",':
            block = []
            for following in lines[index + 1:]:
                if following.strip() in ("},", "}") and len(following) - len(following.lstrip("\t")) == 2:
                    break
                block.append(following)
            return block
    return None


def flags(block):
    return {line.strip() for line in block}


def capture_all(text):
    block = entry_block(text, "EnableGamePadStick")
    if block is None:
        return False
    arguments = re.findall(r'\{\s*Name = "(\w+)"', "\n".join(block))
    return arguments == ["enable"]


def capture_toggle(text):
    """EnableGamePadStick is protected only as Frame:Show is: IsProtectedFunction, no HasRestrictions."""
    stick, show = entry_block(text, "EnableGamePadStick"), entry_block(text, "Show")
    if stick is None or show is None:
        return False
    stick_flags, show_flags = flags(stick), flags(show)
    return ("IsProtectedFunction = true," in stick_flags and "HasRestrictions = true," not in stick_flags
            and "IsProtectedFunction = true," in show_flags)


def movement_stick_readable(text):
    return ("C_GamePad.GetDeviceMappedState()" in text
            and "C_GamePad.StickIndexToConfigName(i - 1)" in text
            and "state.sticks[i].len" in text)


def scripts_need_support(text):
    """HookScript needs a script the region can take; HasScript says whether it can."""
    hook, has = entry_block(text, "HookScript"), entry_block(text, "HasScript")
    return (hook is not None and "RequiresAssignableScript = true," in flags(hook)
            and has is not None and any('Name = "scriptName"' in line for line in has))


PREMISES = [
    ("STICK-CAPTURE-ALL", "Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua", capture_all),
    ("CAPTURE-TOGGLE", "Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua", capture_toggle),
    ("MOVEMENT-STICK-READABLE", "Blizzard_GamepadSharedUtility/InputBindingStack/InputAxisBinding.lua",
     movement_stick_readable),
    ("SCRIPTS-NEED-SUPPORT", "Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua",
     scripts_need_support),
]


def run_premises(export, say):
    failures = 0
    for premise, relative, holds in PREMISES:
        path = pathlib.Path(export) / relative
        try:
            ok = holds(read(path))
            detail = relative
        except OSError as problem:
            ok, detail = False, f"{relative}: {problem}"
        say(f"{'PASS' if ok else 'FAIL'}  premises  {premise}  {detail}")
        if not ok:
            failures += 1
    return failures


# Lua sessions -------------------------------------------------------------------

def new_runtime(ec_folder):
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute(read(HERE / "fakes.lua"))
    lua.execute(read(HERE / "testsPatch01.lua"))
    harness = lua.globals().Harness
    for name in EC_WHEEL_FILES:
        path = pathlib.Path(ec_folder) / name
        if name == EC_WHEEL_FILES[0] or path.exists():
            harness.AddECFile(name, read(path))
    for name in companion_files():
        harness.AddCompanionFile(name, read(ROOT / name))
    return lua, harness


def check_ids(ec_folder):
    _, harness = new_runtime(ec_folder)
    return list(harness.CheckIds().values())


def run_lua_session(session, ec_folder, only, say):
    failures = 0
    for check_id in check_ids(ec_folder):
        if only and check_id not in only:
            continue
        try:
            _, harness = new_runtime(ec_folder)
            ok, message = harness.RunCheck(check_id)
        except Exception as problem:  # a Lua error outside the check, or lupa's
            ok, message = False, f"{type(problem).__name__}: {problem}"
        say(f"{'PASS' if ok else 'FAIL'}  {session}  {check_id}  {message}")
        if not ok:
            failures += 1
    return failures


def main(argv=None):
    parser = argparse.ArgumentParser(description="Patch 01's harness")
    parser.add_argument("sessions", nargs="*", help="any of: " + ", ".join(SESSIONS))
    parser.add_argument("--only", nargs="*", default=[], help="run only these check IDs")
    parser.add_argument("--export", default=str(EXPORT_DEFAULT), help="the UI export's Interface/AddOns")
    parser.add_argument("--quiet", action="store_true", help="print failures and the totals only")
    args = parser.parse_args(argv)
    unknown = [name for name in args.sessions if name not in SESSIONS]
    if unknown:
        parser.error("unknown session(s): " + ", ".join(unknown))
    sessions = args.sessions or SESSIONS

    def say(line):
        if not args.quiet or line.startswith("FAIL"):
            print(line)

    failures = 0
    for session in sessions:
        if session == "premises":
            failures += run_premises(args.export, say)
        else:
            failures += run_lua_session(session, LUA_SESSIONS[session], set(args.only), say)
    print(f"{'OK' if failures == 0 else 'FAILED'}: {failures} failure(s)")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
