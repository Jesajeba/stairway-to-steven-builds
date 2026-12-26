#!/bin/bash
# Downloads the newest release as a player would, checks it, and lets it play by itself. Full logs and pictures are encrypted.
mkdir -p out && cd out
echo "== $(sw_vers -productVersion) $(uname -m), $(sysctl -n machdep.cpu.brand_string), $(($(sysctl -n hw.memsize)/1073741824)) GB"
system_profiler SPDisplaysDataType > gpu.txt; grep -E "Chipset|Metal" gpu.txt
curl -fsSL -o ../Mac.zip https://github.com/Jesajeba/stairway-to-steven-builds/releases/latest/download/Mac.zip
shasum -a 256 ../Mac.zip
ditto -xk ../Mac.zip ..
APP="$(cd .. && pwd)/Stairway to Steven.app"; BIN="$APP/Contents/MacOS/Stairway to Steven"
echo "== architectures: $(lipo -archs "$BIN")"
/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" -c "Print LSMinimumSystemVersion" -c "Print NSMicrophoneUsageDescription" "$APP/Contents/Info.plist"
codesign --verify --deep --strict --verbose=1 "$APP" > sign.txt 2>&1; echo "== signature check: exit $?"; codesign -dv "$APP" 2>&1 | grep -E "Signature|flags"
find "$APP" -name "*.dylib" | while read -r d; do echo "$(basename "$d"): $(lipo -archs "$d")"; done

play() { # name, seconds at most, arguments
	local n=$1 most=$2; shift 2
	echo "== $n"
	"$BIN" --log-file "$PWD/$n.log" "$@" > "$n.out" 2>&1 &
	local p=$! s=0
	while kill -0 $p 2>/dev/null && [ $s -lt $most ]; do
		sleep 5; s=$((s+5))
		[ $((s % 15)) = 0 ] && screencapture -x "$n-$(printf %03d $s).png" 2>/dev/null
	done
	if kill -0 $p 2>/dev/null; then echo "still running after $s s, stopped"; kill $p; sleep 2; kill -9 $p 2>/dev/null; wait $p 2>/dev/null
	else wait $p; echo "ended after $s s, exit code $?"; fi
	grep -aE "^TOUR|^(Metal|Vulkan|OpenGL)" "$n.out"
	echo "errors: $(grep -acE "^(SCRIPT )?ERROR" "$n.out"), crashes: $(grep -ac "handle_crash" "$n.out")"
}
T="--audio-driver Dummy -- --no-mic --no-steam --windowed"
play start 45                      # as a player starts it, without Steam
play headless 400 --headless $T --tour=p0,p1,p2,p3,p4,p5,p6,p7 --stay=10 --save="$PWD/save1"
play simple 120 --rendering-method gl_compatibility $T --tour=p0 --stay=10 --save="$PWD/save2"
play metal 60 --rendering-driver metal $T --tour=p0 --stay=5 --save="$PWD/save3"
play vulkan 60 --rendering-driver vulkan $T --tour=p0 --stay=5 --save="$PWD/save4"
sleep 20
cp ~/Library/Logs/DiagnosticReports/*.ips /Library/Logs/DiagnosticReports/*.ips . 2>/dev/null
echo "crash reports: $(ls *.ips 2>/dev/null | wc -l)"
for f in *.png; do sips -Z 1280 "$f" >/dev/null 2>&1; done
rm -rf save?
cd .. && tar czf out.tgz out && openssl smime -encrypt -binary -aes256 -outform DER -in out.tgz -out logs.enc cert.pem && ls -la logs.enc
grep -q "^TOUR done" out/headless.out
