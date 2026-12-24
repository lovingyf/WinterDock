"""Run native checks with the same explicit activation as entering a game."""
import pathlib
import subprocess
import sys

app = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "build/WinterDock.app").resolve()
process = subprocess.Popen(
    [str(app / "Contents/MacOS/WinterDock"), "--check"],
    stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
)
try:
    for line in process.stdout:
        print(line, end="", flush=True)
        if "PASS: native mouse coordinates" in line:
            # A test launched from a terminal has no recent user activation.
            # Activate once, before the keyboard scenario, as a user would.
            # The installed and worktree apps share a bundle identifier. Resolve
            # the child PID directly so Launch Services cannot activate the old app.
            script = ('ObjC.import("AppKit"); '
                      'var target=$.NSRunningApplication.runningApplicationWithProcessIdentifier('
                      + str(process.pid) + '); var accepted=target.activateWithOptions(2); '
                      'JSON.stringify({accepted:accepted, active:target.isActive, '
                      'target:target.processIdentifier, front:$.NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier})')
            activation = subprocess.run(["osascript", "-l", "JavaScript", "-e", script],
                                        check=True, timeout=5, capture_output=True, text=True)
            print("Native activation:", activation.stdout.strip(), flush=True)

    code = process.wait()
except BaseException:
    process.terminate()
    process.wait(timeout=5)
    raise
sys.exit(code if code >= 0 else 128 - code)
