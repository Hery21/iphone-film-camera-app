import Foundation

/// A parsed 3D LUT. `data` holds `size^3` RGBA float quads, red index varying fastest
/// (the layout `CIColorCube` expects).
public struct CubeLUT: Equatable {
    public let size: Int
    public let data: [Float]
}

public enum CubeLUTError: Error, Equatable {
    case missingSize
    case unsupported1D
    case invalidSize(Int)
    case malformedLine(Int)
    case wrongEntryCount(expected: Int, got: Int)
}

/// Parser for Adobe/Resolve `.cube` 3D LUT files. Assumes the default 0...1 domain.
public enum CubeLUTParser {

    public static func parse(_ text: String) throws -> CubeLUT {
        var size: Int?
        var values: [Float] = []

        let lines = text.components(separatedBy: .newlines)
        for (index, rawLine) in lines.enumerated() {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }

            let parts = line.split(whereSeparator: { $0 == " " || $0 == "\t" }).map(String.init)
            guard let first = parts.first else { continue }

            switch first {
            case "TITLE", "DOMAIN_MIN", "DOMAIN_MAX":
                continue
            case "LUT_1D_SIZE":
                throw CubeLUTError.unsupported1D
            case "LUT_3D_SIZE":
                guard parts.count == 2, let n = Int(parts[1]) else {
                    throw CubeLUTError.malformedLine(index + 1)
                }
                guard n >= 2, n <= 128 else { throw CubeLUTError.invalidSize(n) }
                size = n
            default:
                guard parts.count == 3,
                      let r = Float(parts[0]), let g = Float(parts[1]), let b = Float(parts[2]) else {
                    throw CubeLUTError.malformedLine(index + 1)
                }
                values.append(contentsOf: [r, g, b, 1.0])
            }
        }

        guard let n = size else { throw CubeLUTError.missingSize }
        let expected = n * n * n
        let got = values.count / 4
        guard got == expected else {
            throw CubeLUTError.wrongEntryCount(expected: expected, got: got)
        }
        return CubeLUT(size: n, data: values)
    }
}
