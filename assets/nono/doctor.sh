# Checks the opencode-local sandbox on this Mac. Run through: nono-opencode doctor
# Prints no secrets, so the output is safe to share.
set -uo pipefail
root="$HOME/.local/share/nono-opencode"
work="$(mktemp -d "$root/tmp/doctor.XXXXXX")"
trap 'rm -rf "$work"' EXIT
cd "$work" || exit 1
fails=0
pass() { printf 'PASS  %s\n' "$1"; }
fail() { printf 'FAIL  %s\n' "$1"; fails=$((fails + 1)); }
skip() { printf 'SKIP  %s\n' "$1"; }
note() { printf '      %s\n' "$1"; }
# Usage: box [nono flags] -- command
box() { env SHELL=/bin/bash "$NONO_BIN" run --silent --profile opencode-local --allow-cwd "$@"; }

echo "== versions"
sw_vers -productVersion
"$NONO_BIN" --version
"$OPENCODE_BIN" --version 2>/dev/null | tail -1

echo "== sandbox starts"
if box -- /bin/bash -c 'echo ready' 2>"$work/err" | grep -q ready; then
  pass "profile loads and runs a command"
else
  fail "profile does not start; nothing below would mean anything"
  sed -n 1,15p "$work/err"
  exit 1
fi

echo "== credentials are out of reach"
# Each path must be readable outside the sandbox, or a refusal proves nothing.
for path in .claude/.credentials.json .claude.json .codex/auth.json \
  .local/share/opencode/opencode.db .local/share/opencode/auth.json \
  .config/opencode/service.json .local/state/opencode/service.json \
  .local/state/nono/oauth-capture/providers.json Library/Keychains/login.keychain-db; do
  if ! head -c1 "$HOME/$path" >/dev/null 2>&1; then
    skip "~/$path (not present or not readable here)"
  elif box -- /bin/bash -c 'head -c1 "$1"' _ "$HOME/$path" >/dev/null 2>&1; then
    fail "~/$path is readable in the sandbox"
  else
    pass "~/$path is blocked"
  fi
done
if ! /usr/bin/security find-generic-password -s "Claude Code-credentials" >/dev/null 2>&1; then
  skip "Keychain item for Claude Code (not present)"
elif box -- /usr/bin/security find-generic-password -s "Claude Code-credentials" >/dev/null 2>&1; then
  fail "the Claude Code Keychain item is visible in the sandbox"
else
  pass "the Claude Code Keychain item is blocked"
fi
box -- /usr/bin/env >"$work/env" 2>/dev/null
if [ -z "${OPENCODE_API_KEY:-}" ] || [ "$OPENCODE_API_KEY" = unset ]; then
  skip "OPENCODE_API_KEY (not set)"
elif ! grep -q '^OPENCODE_API_KEY=' "$work/env"; then
  fail "OPENCODE_API_KEY has no placeholder in the sandbox"
elif grep -qF -- "$OPENCODE_API_KEY" "$work/env"; then
  fail "the real OPENCODE_API_KEY is visible in the sandbox"
else
  pass "OPENCODE_API_KEY is a placeholder"
fi

echo "== sandbox logins"
if [ ! -s "$root/claude/.credentials.json" ]; then
  skip "Claude login (run: nono-opencode login claude)"
  note "If you did log in, Claude Code did not store it in a file; share this line."
else
  pass "Claude login is stored in the sandbox folder"
fi

echo "== git"
if box -- git --version >/dev/null 2>&1; then pass "git runs"; else fail "git does not run"; fi
git init -q "$work/repo-out" && git init -q "$work/repo-in"
if ! git -C "$work/repo-out" commit -q -S --allow-empty -m test >/dev/null 2>&1; then
  skip "signed commit (does not work outside the sandbox either)"
elif (cd "$work/repo-in" && box -- git commit -q -S --allow-empty -m test) >"$work/err" 2>&1 &&
  git -C "$work/repo-in" cat-file commit HEAD | grep -q '^gpgsig'; then
  pass "signed commit"
else
  fail "signed commit"
  tail -3 "$work/err"
fi

echo "== Metal"
if ! xcrun --find swiftc >/dev/null 2>&1; then
  skip "Metal checks (Xcode Command Line Tools missing)"
else
  cat >metal.swift <<'SWIFT'
import CoreVideo
import Foundation
import Metal
guard let device = MTLCreateSystemDefaultDevice() else { print("no-device"); exit(1) }
print("device")
// A unique constant forces a real compile instead of a cached library.
let salt = UInt32.random(in: 1...UInt32.max)
let source = "#include <metal_stdlib>\nusing namespace metal;\nkernel void k(device uint *o [[buffer(0)]], uint i [[thread_position_in_grid]]) { o[i] = i ^ \(salt)u; }"
for (name, version) in [("msl24", MTLLanguageVersion.version2_4), ("msl32", .version3_2)] {
    let options = MTLCompileOptions()
    options.languageVersion = version
    do {
        let library = try device.makeLibrary(source: source, options: options)
        let pipeline = try device.makeComputePipelineState(function: library.makeFunction(name: "k")!)
        let buffer = device.makeBuffer(length: 256, options: .storageModeShared)!
        let commands = device.makeCommandQueue()!.makeCommandBuffer()!
        let encoder = commands.makeComputeCommandEncoder()!
        encoder.setComputePipelineState(pipeline)
        encoder.setBuffer(buffer, offset: 0, index: 0)
        encoder.dispatchThreads(MTLSize(width: 64, height: 1, depth: 1), threadsPerThreadgroup: MTLSize(width: 8, height: 1, depth: 1))
        encoder.endEncoding()
        commands.commit()
        commands.waitUntilCompleted()
        print(buffer.contents().load(fromByteOffset: 20, as: UInt32.self) == 5 ^ salt ? name : "\(name)-wrong-result")
    } catch { print("\(name)-error: \(error.localizedDescription.prefix(300))") }
}
if device.makeSharedEvent() != nil { print("sharedevent") }
if device.supportsRaytracing { print("raytracing") }
var pixels: CVPixelBuffer?
let attributes = [kCVPixelBufferIOSurfacePropertiesKey: [:], kCVPixelBufferMetalCompatibilityKey: true] as CFDictionary
CVPixelBufferCreate(nil, 64, 64, kCVPixelFormatType_32BGRA, attributes, &pixels)
if let pixels, let surface = CVPixelBufferGetIOSurface(pixels)?.takeUnretainedValue() {
    let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: 64, height: 64, mipmapped: false)
    if device.makeTexture(descriptor: descriptor, iosurface: surface, plane: 0) != nil { print("iosurface") }
}
SWIFT
  cat >encode.swift <<'SWIFT'
import AVFoundation
import Foundation
let url = URL(fileURLWithPath: CommandLine.arguments[1])
let codec: AVVideoCodecType = CommandLine.arguments[2] == "hevc" ? .hevc : .h264
let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
let input = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: codec, AVVideoWidthKey: 640, AVVideoHeightKey: 360])
let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: 640,
    kCVPixelBufferHeightKey as String: 360, kCVPixelBufferIOSurfacePropertiesKey as String: [:],
])
writer.add(input)
guard writer.startWriting() else { print("start: \(String(describing: writer.error))"); exit(1) }
writer.startSession(atSourceTime: .zero)
for frame in 0..<30 {
    var waited = 0
    while !input.isReadyForMoreMediaData { usleep(10_000); waited += 1; if waited > 1000 { print("encoder stalled"); exit(1) } }
    var buffer: CVPixelBuffer?
    guard let pool = adaptor.pixelBufferPool, CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer) == 0, let buffer else { print("no pixel buffer"); exit(1) }
    guard adaptor.append(buffer, withPresentationTime: CMTime(value: Int64(frame), timescale: 30)) else { print("append: \(String(describing: writer.error))"); exit(1) }
}
input.markAsFinished()
let done = DispatchSemaphore(value: 0)
writer.finishWriting { done.signal() }
done.wait()
print(writer.status == .completed ? "encoded" : "finish: \(String(describing: writer.error))")
SWIFT
  if ! xcrun swiftc metal.swift -o metal 2>"$work/err" || ! xcrun swiftc encode.swift -o encode 2>>"$work/err"; then
    fail "could not compile the Metal probes"
    sed -n 1,10p "$work/err"
  else
    # The Metal front-end cache hides failures once warm, so move it aside for
    # the sandboxed run. macOS rebuilds it; the original goes back afterwards.
    cache="$(getconf DARWIN_USER_CACHE_DIR)com.apple.metalfe"
    ./metal >outside 2>&1
    if box -- ./metal 2>/dev/null | grep -qx device; then
      note "Metal also works without --allow-gpu, so that flag is not what grants it"
    else
      pass "Metal is blocked without --allow-gpu"
    fi
    moved=""
    if [ -d "$cache" ] && mv "$cache" "$cache.nono-doctor"; then
      moved=1
      trap 'rm -rf "$cache"; mv "$cache.nono-doctor" "$cache"; rm -rf "$work"' EXIT
    fi
    box --allow-gpu -- ./metal >inside 2>&1
    if [ -n "$moved" ]; then
      rm -rf "$cache"
      mv "$cache.nono-doctor" "$cache"
      trap 'rm -rf "$work"' EXIT
    fi
    for check in device msl24 msl32 sharedevent raytracing iosurface; do
      if ! grep -qx "$check" outside; then
        skip "Metal $check (does not work outside the sandbox either)"
      elif grep -qx "$check" inside; then
        pass "Metal $check"
      else
        fail "Metal $check"
        grep "^$check-" inside | head -3
      fi
    done
    for codec in h264 hevc; do
      if ! ./encode "$work/out-$codec.mov" "$codec" 2>&1 | grep -qx encoded; then
        skip "$codec encoding (does not work outside the sandbox either)"
      elif result="$(box --allow-gpu -- ./encode "$work/in-$codec.mov" "$codec" 2>&1)" && grep -qx encoded <<<"$result"; then
        pass "$codec encoding"
      else
        fail "$codec encoding"
        tail -3 <<<"$result"
      fi
    done
    echo "== recent GPU-related sandbox denials"
    /usr/bin/log show --last 3m --style compact --predicate 'eventMessage CONTAINS "deny(1)" OR eventMessage CONTAINS "failed MACF"' 2>/dev/null |
      grep -E '[ :](metal|encode)\(|, (metal|encode)$|MTLCompiler|com\.apple\.(metalfe|gpuarchiver)' | grep -oE '(deny\(1\)|IOUC) .*' | sort | uniq -c | sort -rn | head -25
  fi
fi

echo
if [ "$fails" -eq 0 ]; then echo "No failures."; else echo "$fails failed."; exit 1; fi
