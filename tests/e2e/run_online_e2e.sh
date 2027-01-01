#!/bin/sh
# End-to-end: two headless Godot clients play an online match against the
# Firebase emulators (Auth + Realtime Database with this repo's rules on the
# stand-in shared rules). Never touches the live project.
#   sh tests/e2e/run_online_e2e.sh snake_evolution [full|host_leaves]
#   (GODOT=/path/to/godot to override)
set -e
cd "$(dirname "$0")/../.."
GAME="${1:-snake_evolution}"
SCEN="${2:-full}"
GODOT="${GODOT:-$HOME/Applications/Godot.app/Contents/MacOS/Godot}"
if [ -z "$JAVA_HOME" ] && [ -d "$HOME/.local/jdk-21/Contents/Home" ]; then
  export JAVA_HOME="$HOME/.local/jdk-21/Contents/Home"
fi
[ -n "$JAVA_HOME" ] && export PATH="$JAVA_HOME/bin:$PATH"
node tools/rules/build-test-rules.mjs
OUT="$(mktemp -d)"
cat > "$OUT/clients.sh" <<EOS
set -e
EMU="online_db=127.0.0.1:9300 online_auth=127.0.0.1:9399 online_ns=demo-retro-arcade-default-rtdb"
"$GODOT" --headless --path . res://tests/online_e2e.tscn -- role=host game=$GAME scenario=$SCEN dir=$OUT \$EMU online_guest=user://e2e_host_guest.json online_state=user://e2e_host_online.json > $OUT/host.log 2>&1 &
H=\$!
"$GODOT" --headless --path . res://tests/online_e2e.tscn -- role=guest game=$GAME scenario=$SCEN dir=$OUT \$EMU online_guest=user://e2e_guest_guest.json online_state=user://e2e_guest_online.json > $OUT/guest.log 2>&1 &
G=\$!
HS=0; GS=0
wait \$H || HS=\$?
wait \$G || GS=\$?
grep -E "^(PASS|FAIL)|SCRIPT ERROR" $OUT/host.log | sed 's/^/[host]  /'
grep -E "^(PASS|FAIL)|SCRIPT ERROR" $OUT/guest.log | sed 's/^/[guest] /'
exit 0
EOS
npx -y firebase-tools@15 emulators:exec --config firebase/firebase.json --only database,auth --project demo-retro-arcade "sh $OUT/clients.sh"
python3 - "$OUT" "$SCEN" <<'EOP'
import json, sys
d, scen = sys.argv[1], sys.argv[2]
h = json.load(open(d + "/host.json")); g = json.load(open(d + "/guest.json"))
checks = [("host steps all passed (%d)" % h.get("passed", 0), h.get("failed", 1) == 0),
          ("guest steps all passed (%d)" % g.get("passed", 0), g.get("failed", 1) == 0)]
if scen == "crew":
  checks.append(("both phones read the same crew total (%s)" % h.get("total"), h.get("total") == g.get("total") == h.get("expect")))
elif scen == "host_leaves":
  checks.append(("the guest ended the match with no winner when the host left", g.get("result", {}).get("reason") == "host_left" and g["result"].get("winners") == []))
else:
  checks.append(("both phones agree on the winners %s" % h.get("result", {}).get("winners"), sorted(h.get("result", {}).get("winners", [None])) == sorted(g.get("result", {}).get("winners", []))))
  if "final" in h:
    checks.append(("the guest's last snapshot equals the host's final state", h["final"] == g.get("final")))
    secs = max(1.0, h.get("secs", 1))
    print("host sent %d snapshots in %.1f s (%.1f/s); guest used %d" % (h["snaps"], secs, h["snaps"] / secs, g.get("snaps", 0)))
    print("download: host %.1f KB, guest %.1f KB  |  upload: host %.1f KB, guest %.1f KB  (%.1f s match)" % (h["bytes_in"]/1024, g["bytes_in"]/1024, h["bytes_out"]/1024, g["bytes_out"]/1024, secs))
  else:
    checks.append(("both phones agree on the scores", h.get("result", {}).get("scores") == g.get("result", {}).get("scores")))
if scen != "crew":
  print("live data via: host %s, guest %s" % (h.get("mode"), g.get("mode")))
bad = 0
for what, good in checks:
  print(("PASS  " if good else "FAIL  ") + what)
  bad += 0 if good else 1
print("E2E RESULT (%s %s): %s" % (h.get("game", "?"), scen, "OK" if bad == 0 else "FAILED"))
sys.exit(1 if bad else 0)
EOP
