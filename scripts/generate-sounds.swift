#!/usr/bin/env swift
import Foundation

struct Note {
    let freq: Double
    let start: Double
    let duration: Double
    let amp: Double
}

func writeWav(to url: URL, duration totalSeconds: Double, sampleRate: Int = 44100, generator: (Double) -> Double) throws {
    let sampleCount = Int(totalSeconds * Double(sampleRate))
    var samples = [Int16](repeating: 0, count: sampleCount)

    for i in 0..<sampleCount {
        let t = Double(i) / Double(sampleRate)
        let clamped = max(-0.95, min(0.95, generator(t)))
        samples[i] = Int16(clamped * 32767.0)
    }

    var data = Data()
    func appendASCII(_ s: String) { data.append(s.data(using: .ascii)!) }
    func appendUInt32(_ v: UInt32) {
        var le = v.littleEndian
        data.append(Data(bytes: &le, count: 4))
    }
    func appendUInt16(_ v: UInt16) {
        var le = v.littleEndian
        data.append(Data(bytes: &le, count: 2))
    }

    let subchunk2Size = UInt32(sampleCount * 2)
    appendASCII("RIFF")
    appendUInt32(36 + subchunk2Size)
    appendASCII("WAVE")
    appendASCII("fmt ")
    appendUInt32(16)
    appendUInt16(1)
    appendUInt16(1)
    appendUInt32(UInt32(sampleRate))
    appendUInt32(UInt32(sampleRate * 2))
    appendUInt16(2)
    appendUInt16(16)
    appendASCII("data")
    appendUInt32(subchunk2Size)

    samples.withUnsafeBufferPointer { ptr in
        data.append(UnsafeBufferPointer(start: UnsafeRawPointer(ptr.baseAddress!).assumingMemoryBound(to: UInt8.self), count: sampleCount * 2))
    }

    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try data.write(to: url)
}

func renderNotes(_ notes: [Note], harmonics: [(Double, Double)], t: Double) -> Double {
    var acc = 0.0
    for n in notes {
        let dt = t - n.start
        if dt >= 0 && dt < n.duration {
            let env = min(1.0, dt / 0.015) * exp(-3.8 * (dt / n.duration)) * min(1.0, (n.duration - dt) / 0.06)
            var wave = 0.0
            for (mult, w) in harmonics {
                wave += w * sin(2.0 * Double.pi * n.freq * mult * dt)
            }
            acc += n.amp * env * wave
        }
    }
    return acc
}

let outDirPath = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : FileManager.default.currentDirectoryPath + "/Sources/JingleBellCore/Resources/Sounds"
let outDir = URL(fileURLWithPath: outDirPath)

let sleighHarmonics: [(Double, Double)] = [(1.0, 0.55), (2.0, 0.25), (3.1, 0.12), (4.2, 0.08)]

// 1. Gentle Christmas bells (E5-G5-C6-E6-G6 sleigh chime)
try writeWav(to: outDir.appendingPathComponent("christmas_bells.wav"), duration: 3.0) { t in
    let notes = [
        Note(freq: 659.25, start: 0.00, duration: 1.1, amp: 0.36),
        Note(freq: 783.99, start: 0.22, duration: 1.1, amp: 0.34),
        Note(freq: 1046.50, start: 0.44, duration: 1.3, amp: 0.32),
        Note(freq: 1318.51, start: 0.72, duration: 1.4, amp: 0.24),
        Note(freq: 1046.50, start: 1.35, duration: 1.4, amp: 0.28)
    ]
    return renderNotes(notes, harmonics: sleighHarmonics, t: t)
}

// 2. Winter wind ambience (seamless 4.0s filtered noise + soft breeze swell)
var rngState: UInt64 = 0x5EED1234CAFEBABE
func nextWhite() -> Double {
    rngState = rngState &* 6364136223846793005 &+ 1442695040888963407
    let val = Double((rngState >> 33) & 0xFFFFFFFF) / Double(UInt32.max)
    return val * 2.0 - 1.0
}
var lp1 = 0.0
var lp2 = 0.0
let windDur = 4.0
let windSamples = Int(windDur * 44100.0)
var windBuf = [Double](repeating: 0.0, count: windSamples)
for i in 0..<windSamples {
    let t = Double(i) / 44100.0
    let white = nextWhite()
    lp1 += 0.015 * (white - lp1)
    lp2 += 0.008 * (lp1 - lp2)
    let swell = 0.35 + 0.25 * sin(2.0 * Double.pi * t / windDur)
    let loopFade = min(1.0, min(t / 0.12, (windDur - t) / 0.12))
    windBuf[i] = lp2 * 2.4 * swell * loopFade
}
try writeWav(to: outDir.appendingPathComponent("winter_wind.wav"), duration: windDur) { t in
    let idx = min(windSamples - 1, max(0, Int(t * 44100.0)))
    return windBuf[idx]
}

// 3. Snow footsteps (soft crisp snow crunch bursts)
var footBuf = [Double](repeating: 0.0, count: Int(1.2 * 44100.0))
var flp = 0.0
for i in 0..<footBuf.count {
    let t = Double(i) / 44100.0
    let w = nextWhite()
    flp += 0.18 * (w - flp)
    let hp = w - flp
    let step1 = (t >= 0.05 && t < 0.24) ? exp(-18.0 * (t - 0.05)) * sin(Double.pi * (t - 0.05) / 0.19) : 0.0
    let step2 = (t >= 0.55 && t < 0.74) ? exp(-18.0 * (t - 0.55)) * sin(Double.pi * (t - 0.55) / 0.19) : 0.0
    footBuf[i] = (hp * 0.45 + flp * 0.35) * (step1 + step2) * 0.65
}
try writeWav(to: outDir.appendingPathComponent("snow_footsteps.wav"), duration: 1.2) { t in
    let idx = min(footBuf.count - 1, max(0, Int(t * 44100.0)))
    return footBuf[idx]
}

// 4. Festive notification chime (short cheerful 4-note celesta/bell phrase)
try writeWav(to: outDir.appendingPathComponent("festive_chime.wav"), duration: 1.8) { t in
    let notes = [
        Note(freq: 523.25, start: 0.00, duration: 0.7, amp: 0.38),
        Note(freq: 659.25, start: 0.16, duration: 0.7, amp: 0.35),
        Note(freq: 783.99, start: 0.32, duration: 0.8, amp: 0.35),
        Note(freq: 1046.50, start: 0.48, duration: 1.2, amp: 0.32)
    ]
    return renderNotes(notes, harmonics: sleighHarmonics, t: t)
}

print("Generated 4 JingleBell WAV audio assets in \(outDir.path)")
