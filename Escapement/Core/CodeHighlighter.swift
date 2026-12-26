import Foundation
import SwiftUI

enum CodeHighlighter: Sendable {
    private static let keywords: Set<String> = [
        "let", "var", "const", "type", "transition", "withAnimation",
        "Spring", "CASpringAnimation", "forKey", "return"
    ]

    private static let symbols: Set<String> = [
        "duration", "bounce", "mass", "stiffness", "damping",
        "initialVelocity", "velocity", "keyPath", "offset", "target",
        "linear", "transform", "layer", "add", "anim", "spring"
    ]

    static func highlight(_ code: String, format: ExportFormat, theme: HorologyTheme) -> AttributedString {
        var result = AttributedString()
        let lines = code.split(separator: "\n", omittingEmptySubsequences: false)
        var inBlockComment = false

        for (lineIdx, rawLine) in lines.enumerated() {
            let line = String(rawLine)
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if inBlockComment {
                var chunk = AttributedString(line)
                chunk.foregroundColor = theme.codeComment
                result.append(chunk)
                if line.contains("*/") { inBlockComment = false }
            } else if trimmed.hasPrefix("//") {
                var chunk = AttributedString(line)
                chunk.foregroundColor = theme.codeComment
                result.append(chunk)
            } else if trimmed.hasPrefix("/*") {
                var chunk = AttributedString(line)
                chunk.foregroundColor = theme.codeComment
                result.append(chunk)
                if !line.contains("*/") { inBlockComment = true }
            } else if format == .aiSpec && trimmed.hasPrefix("#") {
                var chunk = AttributedString(line)
                chunk.foregroundColor = theme.codeKeyword
                result.append(chunk)
            } else {
                // Split inline trailing comment safely
                if let commentRange = line.range(of: "//") {
                    let before = String(line[..<commentRange.lowerBound])
                    let after = String(line[commentRange.lowerBound...])
                    result.append(tokenizeLine(before, format: format, theme: theme))
                    var cChunk = AttributedString(after)
                    cChunk.foregroundColor = theme.codeComment
                    result.append(cChunk)
                } else {
                    result.append(tokenizeLine(line, format: format, theme: theme))
                }
            }

            if lineIdx < lines.count - 1 {
                result.append(AttributedString("\n"))
            }
        }
        return result
    }

    private static func tokenizeLine(_ line: String, format: ExportFormat, theme: HorologyTheme) -> AttributedString {
        var out = AttributedString()
        let chars = Array(line)
        var i = 0

        while i < chars.count {
            let ch = chars[i]

            // Quoted string literal
            if ch == "\"" {
                var j = i + 1
                while j < chars.count && chars[j] != "\"" {
                    j += 1
                }
                if j < chars.count { j += 1 }
                var chunk = AttributedString(String(chars[i..<j]))
                chunk.foregroundColor = theme.brass
                out.append(chunk)
                i = j
                continue
            }

            // Number (with optional leading negative sign when not part of identifier, and optional %, ms, s)
            let isNumberStart = ch.isNumber || (ch == "-" && i + 1 < chars.count && chars[i + 1].isNumber)
            if isNumberStart && (i == 0 || (!chars[i - 1].isLetter && chars[i - 1] != "_")) {
                var j = i + 1
                while j < chars.count && (chars[j].isNumber || chars[j] == ".") {
                    j += 1
                }
                if j < chars.count && chars[j] == "%" {
                    j += 1
                } else if j + 1 < chars.count && chars[j] == "m" && chars[j + 1] == "s" {
                    j += 2
                }
                var chunk = AttributedString(String(chars[i..<j]))
                chunk.foregroundColor = theme.codeNumber
                out.append(chunk)
                i = j
                continue
            }

            // Identifier / keyword
            if ch.isLetter || ch == "_" || ch == "@" || (format == .cssLinear && ch == "-" && i + 1 < chars.count && chars[i + 1] == "-") {
                var j = i + 1
                while j < chars.count && (chars[j].isLetter || chars[j].isNumber || chars[j] == "_" || chars[j] == "-") {
                    j += 1
                }
                let word = String(chars[i..<j])
                var chunk = AttributedString(word)
                if word.hasPrefix("--") || symbols.contains(word) {
                    chunk.foregroundColor = theme.codeSymbol
                } else if keywords.contains(word) {
                    chunk.foregroundColor = theme.codeKeyword
                } else {
                    chunk.foregroundColor = theme.codeText
                }
                out.append(chunk)
                i = j
                continue
            }

            // Punctuation / whitespace
            var chunk = AttributedString(String(ch))
            chunk.foregroundColor = theme.codeText
            out.append(chunk)
            i += 1
        }

        return out
    }
}
