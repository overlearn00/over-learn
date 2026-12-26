import Foundation

/// Une cellule. Le site sait aussi écrire une date ; aucun export n'en contient.
public enum SheetCell: Sendable, Equatable {
    case text(String)
    case number(Int)

    /// Ce que le CSV en écrit.
    public var plain: String {
        switch self {
        case .text(let value): return value
        case .number(let value): return String(value)
        }
    }
}

/**
 UN VRAI CLASSEUR `.xlsx` (lot A4) — port de `apps/web/lib/xlsx.ts`, sans bibliothèque.

 Le format est une archive ZIP de sept fichiers XML. Une cellule qui commence par `=`
 reste un TEXTE, parce que son type est écrit dans la cellule : pas d'apostrophe ici.
 */
public enum Workbook {
    /// La première ligne est l'en-tête : grasse, figée, avec les filtres.
    public static func write(sheet name: String, _ rows: [[SheetCell]]) -> Data {
        var strings = SharedStrings()
        // La feuille d'abord : elle numérote les chaînes au passage.
        let sheet = drawn(rows, &strings)
        return ZipArchive.write([
            ("[Content_Types].xml", types),
            ("_rels/.rels", relations),
            ("xl/workbook.xml", workbook(name)),
            ("xl/_rels/workbook.xml.rels", workbookRelations),
            ("xl/styles.xml", styles),
            ("xl/sharedStrings.xml", strings.xml),
            ("xl/worksheets/sheet1.xml", sheet),
        ])
    }

    /// `0` → `A`, `26` → `AA`.
    static func columnName(_ index: Int) -> String {
        let letters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")
        var name = ""
        var rest = index
        while rest >= 0 {
            name = String(letters[rest % letters.count]) + name
            rest = rest / letters.count - 1
        }
        return name
    }

    /// Trente et un caractères, et sans `[ ] : * ? / \` : au-delà, le tableur
    /// « répare » le fichier.
    static func sheetName(_ name: String) -> String {
        let allowed = String(name.map { "[]:*?/\\".contains($0) ? " " : $0 })
        let short = allowed.trimmingCharacters(in: .whitespaces).prefix(31)
        let trimmed = short.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? "Export" : trimmed
    }

    // -------------------------------------------------------------- la feuille

    private static func drawn(_ rows: [[SheetCell]], _ strings: inout SharedStrings) -> String {
        let widths = measured(rows)
        let extent =
            rows.isEmpty ? "A1" : "A1:\(columnName(max(widths.count - 1, 0)))\(rows.count)"
        var xml = header
        xml += #"<worksheet xmlns="\#(main)"><dimension ref="\#(extent)"/>"#
        xml += #"<sheetViews><sheetView workbookViewId="0">"#
        xml += #"<pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/>"#
        xml += #"</sheetView></sheetViews><sheetFormatPr defaultRowHeight="15"/>"#
        if !widths.isEmpty {
            xml += "<cols>"
            for (index, width) in widths.enumerated() {
                let number = index + 1
                xml += #"<col min="\#(number)" max="\#(number)" width="\#(width)" customWidth="1"/>"#
            }
            xml += "</cols>"
        }
        xml += "<sheetData>"
        for (index, row) in rows.enumerated() {
            xml += #"<row r="\#(index + 1)">"#
            for (column, cell) in row.enumerated() {
                let style = index == 0 ? #" s="1""# : ""
                xml += #"<c r="\#(columnName(column))\#(index + 1)"\#(style)"#
                switch cell {
                case .number(let value): xml += "><v>\(value)</v></c>"
                case .text(let value): xml += #" t="s"><v>\#(strings.number(value))</v></c>"#
                }
            }
            xml += "</row>"
        }
        xml += "</sheetData>"
        if rows.count > 1 { xml += #"<autoFilter ref="\#(extent)"/>"# }
        return xml + "</worksheet>"
    }

    /// En caractères de la police du tableur, pas en points d'écran.
    private static func measured(_ rows: [[SheetCell]]) -> [Int] {
        var widths: [Int] = []
        for row in rows {
            for (column, cell) in row.enumerated() {
                let length: Int
                switch cell {
                case .text(let value): length = value.utf16.count
                case .number: length = 6
                }
                if column == widths.count { widths.append(10) }
                widths[column] = max(widths[column], min(length + 2, 60))
            }
        }
        return widths
    }

    /// La table des textes : une cellule porte le numéro du sien.
    private struct SharedStrings {
        private var numbers: [[UInt8]: Int] = [:]
        private var values: [String] = []
        private var uses = 0

        /// Comparés octet par octet : pour Swift, deux écritures d'un même accent sont
        /// égales, et l'une remplacerait l'autre dans le fichier.
        mutating func number(_ value: String) -> Int {
            uses += 1
            let bytes = Array(value.utf8)
            if let known = numbers[bytes] { return known }
            numbers[bytes] = values.count
            values.append(value)
            return values.count - 1
        }

        /// `preserve` : sans lui, une espace en début ou en fin de texte se perd.
        var xml: String {
            var xml = Workbook.header
            xml += #"<sst xmlns="\#(Workbook.main)" count="\#(uses)" uniqueCount="\#(values.count)">"#
            for value in values {
                xml += #"<si><t xml:space="preserve">\#(Workbook.escaped(value))</t></si>"#
            }
            return xml + "</sst>"
        }
    }

    /// XML interdit les caractères de contrôle, même échappés : on les retire.
    private static func escaped(_ value: String) -> String {
        var result = String.UnicodeScalarView()
        for scalar in value.unicodeScalars {
            switch scalar {
            case "&": result.append(contentsOf: "&amp;".unicodeScalars)
            case "<": result.append(contentsOf: "&lt;".unicodeScalars)
            case ">": result.append(contentsOf: "&gt;".unicodeScalars)
            case "\"": result.append(contentsOf: "&quot;".unicodeScalars)
            case "\t", "\n", "\r": result.append(scalar)
            default: if scalar.value >= 0x20 { result.append(scalar) }
            }
        }
        return String(result)
    }

    // ------------------------------------------------------- les parties fixes

    private static let header = #"<?xml version="1.0" encoding="UTF-8" standalone="yes"?>"#
    private static let main = "http://schemas.openxmlformats.org/spreadsheetml/2006/main"
    private static let document =
        "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
    private static let package = "http://schemas.openxmlformats.org/package/2006"
    private static let kind = "application/vnd.openxmlformats-officedocument.spreadsheetml"

    private static func workbook(_ name: String) -> String {
        header + #"<workbook xmlns="\#(main)" xmlns:r="\#(document)"><sheets>"#
            + #"<sheet name="\#(escaped(sheetName(name)))" sheetId="1" r:id="rId1"/>"#
            + "</sheets></workbook>"
    }

    /// Le minimum qu'un tableur ouvre sans proposer de réparer le fichier.
    private static let styles = [
        header, #"<styleSheet xmlns="\#(main)">"#,
        #"<fonts count="2"><font><sz val="11"/><name val="Calibri"/></font>"#,
        #"<font><b/><sz val="11"/><name val="Calibri"/></font></fonts>"#,
        #"<fills count="2"><fill><patternFill patternType="none"/></fill>"#,
        #"<fill><patternFill patternType="gray125"/></fill></fills>"#,
        #"<borders count="1"><border/></borders>"#,
        #"<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/>"#,
        #"</cellStyleXfs><cellXfs count="2">"#,
        #"<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>"#,
        #"<xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/>"#,
        #"</cellXfs><cellStyles count="1">"#,
        #"<cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles></styleSheet>"#,
    ].joined()

    private static let types = [
        header, #"<Types xmlns="\#(package)/content-types">"#,
        #"<Default Extension="rels" "#,
        #"ContentType="application/vnd.openxmlformats-package.relationships+xml"/>"#,
        #"<Default Extension="xml" ContentType="application/xml"/>"#,
        #"<Override PartName="/xl/workbook.xml" ContentType="\#(kind).sheet.main+xml"/>"#,
        #"<Override PartName="/xl/worksheets/sheet1.xml" ContentType="\#(kind).worksheet+xml"/>"#,
        #"<Override PartName="/xl/styles.xml" ContentType="\#(kind).styles+xml"/>"#,
        #"<Override PartName="/xl/sharedStrings.xml" "#,
        #"ContentType="\#(kind).sharedStrings+xml"/></Types>"#,
    ].joined()

    private static let relations = [
        header, #"<Relationships xmlns="\#(package)/relationships">"#,
        #"<Relationship Id="rId1" Type="\#(document)/officeDocument" "#,
        #"Target="xl/workbook.xml"/></Relationships>"#,
    ].joined()

    private static let workbookRelations = [
        header, #"<Relationships xmlns="\#(package)/relationships">"#,
        #"<Relationship Id="rId1" Type="\#(document)/worksheet" Target="worksheets/sheet1.xml"/>"#,
        #"<Relationship Id="rId2" Type="\#(document)/styles" Target="styles.xml"/>"#,
        #"<Relationship Id="rId3" Type="\#(document)/sharedStrings" "#,
        #"Target="sharedStrings.xml"/></Relationships>"#,
    ].joined()
}

/**
 UNE ARCHIVE ZIP, RANGÉE SANS COMPRESSION : le système sait en ouvrir une, pas en
 écrire une. Un tableur lit les deux.

 Les entrées portent toutes la même date : deux exports du même contenu donnent deux
 fichiers identiques, et l'heure de l'appareil n'a rien à y faire.
 */
enum ZipArchive {
    /// Midi, le 1er janvier 1980 : le premier jour que le format sait écrire.
    private static let time: UInt16 = 12 << 11
    private static let day: UInt16 = 1 << 5 | 1
    private static let version: UInt16 = 20

    static func write(_ parts: [(path: String, content: String)]) -> Data {
        var archive = Data()
        var directory = Data()
        for part in parts {
            let (path, content) = (Data(part.path.utf8), Data(part.content.utf8))
            let start = UInt32(archive.count)
            // Ce que l'entrée et sa ligne au répertoire disent toutes les deux.
            var shared = Data()
            shared.append(version)
            shared.append(UInt16(0))
            shared.append(UInt16(0))
            shared.append(time)
            shared.append(day)
            shared.append(checksum(content))
            shared.append(UInt32(content.count))
            shared.append(UInt32(content.count))
            shared.append(UInt16(path.count))
            shared.append(UInt16(0))

            archive.append(UInt32(0x0403_4B50))
            archive.append(shared)
            archive.append(path)
            archive.append(content)

            directory.append(UInt32(0x0201_4B50))
            directory.append(version)
            directory.append(shared)
            // Ni commentaire, ni second disque, ni attributs.
            directory.append(Data(count: 10))
            directory.append(start)
            directory.append(path)
        }
        let start = UInt32(archive.count)
        archive.append(directory)
        archive.append(UInt32(0x0605_4B50))
        archive.append(UInt32(0))
        archive.append(UInt16(parts.count))
        archive.append(UInt16(parts.count))
        archive.append(UInt32(directory.count))
        archive.append(start)
        archive.append(UInt16(0))
        return archive
    }

    /// La somme CRC-32, qu'un tableur vérifie à l'ouverture.
    static func checksum(_ data: Data) -> UInt32 {
        ~data.reduce(~0) { sum, byte in
            table[Int((sum ^ UInt32(byte)) & 0xFF)] ^ (sum >> 8)
        }
    }

    private static let table: [UInt32] = (0..<256).map { index in
        (0..<8).reduce(UInt32(index)) { value, _ in
            value & 1 == 1 ? 0xEDB8_8320 ^ (value >> 1) : value >> 1
        }
    }
}

extension Data {
    /// Le format ZIP écrit l'octet de poids faible en premier.
    fileprivate mutating func append<Number: FixedWidthInteger>(_ number: Number) {
        Swift.withUnsafeBytes(of: number.littleEndian) { append(contentsOf: $0) }
    }
}
