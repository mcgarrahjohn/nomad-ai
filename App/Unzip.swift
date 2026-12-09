import Foundation
import Compression

/// Minimal streaming ZIP extractor — enough for the compiled Core ML model
/// archives, which are plain stored/deflated entries. Memory stays bounded
/// regardless of archive size, so multi-GB models extract safely on a phone.
enum Unzip {
    enum UnzipError: LocalizedError {
        case notAZip, unsupportedCompression(UInt16), corrupt

        var errorDescription: String? {
            switch self {
            case .notAZip: return "That download isn't a valid archive."
            case .unsupportedCompression(let m): return "Unsupported archive compression (method \(m))."
            case .corrupt: return "The archive is damaged — download it again."
            }
        }
    }

    private struct Entry {
        let name: String
        let method: UInt16
        let compressedSize: UInt64
        let uncompressedSize: UInt64
        let localHeaderOffset: UInt64
    }

    /// Extracts `zipURL` into `destination`, reporting 0...1 progress.
    static func extract(_ zipURL: URL, to destination: URL,
                        progress: ((Double) -> Void)? = nil) throws {
        let handle = try FileHandle(forReadingFrom: zipURL)
        defer { try? handle.close() }
        let fileSize = (try FileManager.default.attributesOfItem(atPath: zipURL.path)[.size] as? UInt64) ?? 0

        let entries = try readCentralDirectory(handle: handle, fileSize: fileSize)
        guard !entries.isEmpty else { throw UnzipError.notAZip }

        let totalBytes = entries.reduce(UInt64(0)) { $0 + $1.uncompressedSize }
        var writtenBytes: UInt64 = 0
        try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)

        for entry in entries {
            // Reject path traversal before touching the filesystem.
            let cleanName = entry.name.replacingOccurrences(of: "\\", with: "/")
            guard !cleanName.hasPrefix("/"), !cleanName.contains("..") else { continue }
            if cleanName.hasPrefix("__MACOSX/") || cleanName.hasSuffix("/.DS_Store") { continue }

            let outURL = destination.appendingPathComponent(cleanName)
            if cleanName.hasSuffix("/") {
                try FileManager.default.createDirectory(at: outURL, withIntermediateDirectories: true)
                continue
            }
            try FileManager.default.createDirectory(at: outURL.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)

            let dataStart = try localDataOffset(handle: handle, entry: entry)
            try handle.seek(toOffset: dataStart)

            FileManager.default.createFile(atPath: outURL.path, contents: nil)
            guard let out = FileHandle(forWritingAtPath: outURL.path) else { throw UnzipError.corrupt }
            defer { try? out.close() }

            switch entry.method {
            case 0:  // stored
                var remaining = entry.compressedSize
                while remaining > 0 {
                    let chunk = min(remaining, 1 << 20)
                    guard let data = try handle.read(upToCount: Int(chunk)), !data.isEmpty else {
                        throw UnzipError.corrupt
                    }
                    try out.write(contentsOf: data)
                    remaining -= UInt64(data.count)
                    writtenBytes += UInt64(data.count)
                    progress.map { $0(totalBytes > 0 ? Double(writtenBytes) / Double(totalBytes) : 0) }
                }
            case 8:  // deflate
                try inflate(from: handle, compressedSize: entry.compressedSize, to: out) { produced in
                    writtenBytes += UInt64(produced)
                    progress.map { $0(totalBytes > 0 ? Double(writtenBytes) / Double(totalBytes) : 0) }
                }
            default:
                throw UnzipError.unsupportedCompression(entry.method)
            }
        }
    }

    /// Streams a deflate entry through libcompression into `out`.
    private static func inflate(from handle: FileHandle, compressedSize: UInt64,
                                to out: FileHandle, wrote: (Int) -> Void) throws {
        let bufferSize = 1 << 20
        let streamPtr = UnsafeMutablePointer<compression_stream>.allocate(capacity: 1)
        defer { streamPtr.deallocate() }
        guard compression_stream_init(streamPtr, COMPRESSION_STREAM_DECODE, COMPRESSION_ZLIB)
                == COMPRESSION_STATUS_OK else { throw UnzipError.corrupt }
        defer { compression_stream_destroy(streamPtr) }

        let dstBuffer = UnsafeMutablePointer<UInt8>.allocate(capacity: bufferSize)
        defer { dstBuffer.deallocate() }

        var remaining = compressedSize
        var finished = false

        while !finished {
            let chunkSize = Int(min(remaining, UInt64(bufferSize)))
            let input = chunkSize > 0 ? (try handle.read(upToCount: chunkSize) ?? Data()) : Data()
            remaining -= UInt64(input.count)
            let isLast = remaining == 0

            try input.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
                streamPtr.pointee.src_ptr = raw.bindMemory(to: UInt8.self).baseAddress
                    ?? UnsafePointer<UInt8>(bitPattern: 1)!
                streamPtr.pointee.src_size = input.count

                repeat {
                    streamPtr.pointee.dst_ptr = dstBuffer
                    streamPtr.pointee.dst_size = bufferSize
                    let status = compression_stream_process(streamPtr, isLast ? Int32(COMPRESSION_STREAM_FINALIZE.rawValue) : 0)
                    let produced = bufferSize - streamPtr.pointee.dst_size
                    if produced > 0 {
                        try out.write(contentsOf: Data(bytes: dstBuffer, count: produced))
                        wrote(produced)
                    }
                    switch status {
                    case COMPRESSION_STATUS_END: finished = true
                    case COMPRESSION_STATUS_OK: break
                    default: throw UnzipError.corrupt
                    }
                } while streamPtr.pointee.src_size > 0 && !finished
            }
            if input.isEmpty { finished = true }
        }
    }

    // MARK: Central directory parsing

    private static func readCentralDirectory(handle: FileHandle, fileSize: UInt64) throws -> [Entry] {
        // End of Central Directory is within the last 64KB (comment max is 64KB).
        let tailSize = Int(min(fileSize, 66_000))
        try handle.seek(toOffset: fileSize - UInt64(tailSize))
        guard let tail = try handle.read(upToCount: tailSize) else { throw UnzipError.notAZip }

        guard let eocdIndex = lastIndex(of: [0x50, 0x4b, 0x05, 0x06], in: tail) else {
            throw UnzipError.notAZip
        }
        var count = Int(tail.u16(eocdIndex + 10))
        var cdOffset = UInt64(tail.u32(eocdIndex + 16))
        var cdSize = UInt64(tail.u32(eocdIndex + 12))

        // ZIP64 when the 32-bit fields are saturated.
        if cdOffset == 0xFFFF_FFFF || count == 0xFFFF,
           let locIndex = lastIndex(of: [0x50, 0x4b, 0x06, 0x07], in: tail) {
            let zip64EOCDOffset = tail.u64(locIndex + 8)
            try handle.seek(toOffset: zip64EOCDOffset)
            if let z = try handle.read(upToCount: 56), z.count >= 56 {
                count = Int(z.u64(32))
                cdSize = z.u64(40)
                cdOffset = z.u64(48)
            }
        }

        try handle.seek(toOffset: cdOffset)
        guard let cd = try handle.read(upToCount: Int(cdSize)) else { throw UnzipError.corrupt }

        var entries: [Entry] = []
        var p = 0
        for _ in 0..<count {
            guard p + 46 <= cd.count, cd.u32(p) == 0x0201_4b50 else { break }
            let method = cd.u16(p + 10)
            var compressed = UInt64(cd.u32(p + 20))
            var uncompressed = UInt64(cd.u32(p + 24))
            let nameLen = Int(cd.u16(p + 28))
            let extraLen = Int(cd.u16(p + 30))
            let commentLen = Int(cd.u16(p + 32))
            var localOffset = UInt64(cd.u32(p + 42))
            let nameStart = p + 46
            guard nameStart + nameLen <= cd.count else { break }
            let name = String(decoding: cd[nameStart..<(nameStart + nameLen)], as: UTF8.self)

            // ZIP64 extra field (0x0001) supplies 64-bit sizes/offset.
            if uncompressed == 0xFFFF_FFFF || compressed == 0xFFFF_FFFF || localOffset == 0xFFFF_FFFF {
                var e = nameStart + nameLen
                let extraEnd = e + extraLen
                while e + 4 <= extraEnd, e + 4 <= cd.count {
                    let tag = cd.u16(e), size = Int(cd.u16(e + 2))
                    if tag == 0x0001 {
                        var q = e + 4
                        if uncompressed == 0xFFFF_FFFF, q + 8 <= cd.count { uncompressed = cd.u64(q); q += 8 }
                        if compressed == 0xFFFF_FFFF, q + 8 <= cd.count { compressed = cd.u64(q); q += 8 }
                        if localOffset == 0xFFFF_FFFF, q + 8 <= cd.count { localOffset = cd.u64(q) }
                        break
                    }
                    e += 4 + size
                }
            }

            entries.append(Entry(name: name, method: method,
                                 compressedSize: compressed, uncompressedSize: uncompressed,
                                 localHeaderOffset: localOffset))
            p = nameStart + nameLen + extraLen + commentLen
        }
        return entries
    }

    /// Local headers repeat the name/extra lengths; data starts after them.
    private static func localDataOffset(handle: FileHandle, entry: Entry) throws -> UInt64 {
        try handle.seek(toOffset: entry.localHeaderOffset)
        guard let header = try handle.read(upToCount: 30), header.count == 30,
              header.u32(0) == 0x0403_4b50 else { throw UnzipError.corrupt }
        let nameLen = UInt64(header.u16(26))
        let extraLen = UInt64(header.u16(28))
        return entry.localHeaderOffset + 30 + nameLen + extraLen
    }

    private static func lastIndex(of signature: [UInt8], in data: Data) -> Int? {
        guard data.count >= signature.count else { return nil }
        var i = data.count - signature.count
        while i >= 0 {
            var match = true
            for (k, b) in signature.enumerated() where data[data.startIndex + i + k] != b {
                match = false
                break
            }
            if match { return i }
            i -= 1
        }
        return nil
    }
}

private extension Data {
    func u16(_ offset: Int) -> UInt16 {
        guard offset + 2 <= count else { return 0 }
        let b = self[startIndex + offset..<startIndex + offset + 2]
        return b.withUnsafeBytes { UInt16(littleEndian: $0.loadUnaligned(as: UInt16.self)) }
    }
    func u32(_ offset: Int) -> UInt32 {
        guard offset + 4 <= count else { return 0 }
        let b = self[startIndex + offset..<startIndex + offset + 4]
        return b.withUnsafeBytes { UInt32(littleEndian: $0.loadUnaligned(as: UInt32.self)) }
    }
    func u64(_ offset: Int) -> UInt64 {
        guard offset + 8 <= count else { return 0 }
        let b = self[startIndex + offset..<startIndex + offset + 8]
        return b.withUnsafeBytes { UInt64(littleEndian: $0.loadUnaligned(as: UInt64.self)) }
    }
}
