import Foundation

/// Визуальный маркер: тонкая полоска чёрно-белых ячеек у верхнего края экрана.
/// Кодирует 32-битный тег приложения (CRC32 от bundle id). Скриншот iOS — PNG без потерь,
/// поэтому маркер можно считать из пикселей даже при любом масштабе (2x/3x).
///
/// Раскладка: [8 синхро-ячеек][32 бита тега][8 бит CRC8] = 48 ячеек,
/// занимают левую половину ширины экрана (`widthFraction`), чёрный = 1.
public enum BugReportMarker {
    public static let sync: [Bool] = [true, false, true, true, false, false, true, false]
    public static let cellCount = 8 + 32 + 8
    public static let widthFraction: Double = 0.5
    /// Высота полоски в пунктах.
    public static let heightPoints: Double = 1.5

    public static func encode(tag: UInt32) -> [Bool] {
        var cells = sync
        for i in (0..<32).reversed() { cells.append((tag >> UInt32(i)) & 1 == 1) }
        let crc = crc8(tag)
        for i in (0..<8).reversed() { cells.append((crc >> UInt8(i)) & 1 == 1) }
        return cells
    }

    public static func decode(cells: [Bool]) -> UInt32? {
        guard cells.count == cellCount, Array(cells[0..<8]) == sync else { return nil }
        var tag: UInt32 = 0
        for i in 0..<32 { tag = (tag << 1) | (cells[8 + i] ? 1 : 0) }
        var crc: UInt8 = 0
        for i in 0..<8 { crc = (crc << 1) | (cells[40 + i] ? 1 : 0) }
        return crc == crc8(tag) ? tag : nil
    }

    public static func tag(for bundleID: String) -> UInt32 { crc32(Array(bundleID.utf8)) }
    public static func string(for tag: UInt32) -> String { String(format: "%08X", tag) }

    static func crc8(_ value: UInt32) -> UInt8 {
        var crc: UInt8 = 0
        for shift in stride(from: 24, through: 0, by: -8) {
            crc ^= UInt8((value >> UInt32(shift)) & 0xFF)
            for _ in 0..<8 { crc = (crc & 0x80) != 0 ? (crc << 1) ^ 0x07 : (crc << 1) }
        }
        return crc
    }

    public static func crc32(_ bytes: [UInt8]) -> UInt32 {
        var crc: UInt32 = 0xFFFF_FFFF
        for b in bytes {
            crc ^= UInt32(b)
            for _ in 0..<8 { crc = (crc & 1) != 0 ? (crc >> 1) ^ 0xEDB8_8320 : (crc >> 1) }
        }
        return ~crc
    }
}
