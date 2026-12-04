//
//  Text.swift
//  Kit
//
//  Created by Serhiy Mytrovtsiy on 08/09/2024
//  Using Swift 5.0
//  Running on macOS 14.6
//
//  Copyright © 2024 Serhiy Mytrovtsiy. All rights reserved.
//  

import Cocoa

public class TextWidget: WidgetWrapper {
    private var value: String = ""
    private static let variableRegex = try? NSRegularExpression(pattern: "(\\$[a-zA-Z0-9_]+)(?:\\.([a-zA-Z0-9_]+))?")
    
    public init(title: String, preview: Bool = false) {
        super.init(.text, title: title, frame: CGRect(
            x: 0,
            y: Constants.Widget.margin.y,
            width: 30 + (2*Constants.Widget.margin.x),
            height: Constants.Widget.height - (2*Constants.Widget.margin.y)
        ))
        
        if preview {
            self.value = "Text"
        }
        
        self.canDrawConcurrently = true
    }
    
    required public init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    public override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        var value: String = ""
        self.queue.sync {
            value = self.value
        }

        if value.isEmpty {
            self.setWidth(0)
            return
        }

        let lines = Self.displayLines(value)
        let twoLines = lines.count == 2
        let style = NSMutableParagraphStyle()
        style.alignment = twoLines ? .left : .center
        let strings = lines.enumerated().map { index, line in
            let label = twoLines && index == 0
            return NSAttributedString(string: line, attributes: [
                .font: NSFont.systemFont(ofSize: label ? 7 : 12, weight: label ? .light : .regular),
                .foregroundColor: NSColor.textColor,
                .paragraphStyle: style
            ])
        }
        let textWidth = strings.map {
            $0.boundingRect(
                with: CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin, .usesFontLeading]
            ).width
        }.max() ?? 0
        let width = (textWidth + Constants.Widget.margin.x * 2).roundedUpToNearestTen()

        for (index, string) in strings.enumerated() {
            // Match Mini's existing label/value geometry within the menu bar's fixed height.
            let label = twoLines && index == 0
            let y: CGFloat = twoLines ? (label ? 12 : 1) : (Constants.Widget.height - 12 - 1) / 2
            let height: CGFloat = twoLines ? (label ? 7 : 13) : 12
            string.draw(with: CGRect(
                x: Constants.Widget.margin.x,
                y: y,
                width: width - Constants.Widget.margin.x * 2,
                height: height
            ))
        }

        self.setWidth(width)
    }

    /// A literal \n in the one-line format field separates a top label from its value.
    /// Keep at most two display rows; preserve further text on the second row.
    public static func displayLines(_ value: String) -> [String] {
        let normalized = value
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .replacingOccurrences(of: "\\n", with: "\n")
        let lines = normalized.components(separatedBy: "\n")
        guard lines.count > 2 else { return lines }
        return [lines[0], lines.dropFirst().joined(separator: " ")]
    }
    
    public func setValue(_ newValue: String) {
        let updated = self.queue.sync { () -> Bool in
            guard self.value != newValue else { return false }
            self.value = newValue
            return true
        }
        guard updated else { return }
        DispatchQueue.main.async(execute: {
            self.needsDisplay = true
        })
    }
    
    static public func parseText(_ raw: String) -> [KeyValue_t] {
        var pairs: [KeyValue_t] = []
        guard let regex = TextWidget.variableRegex else { return pairs }
        let matches = regex.matches(in: raw, range: NSRange(raw.startIndex..., in: raw))
        for match in matches {
            if let keyRange = Range(match.range(at: 1), in: raw) {
                let key = String(raw[keyRange])
                let value: String?
                if match.range(at: 2).location != NSNotFound, let valueRange = Range(match.range(at: 2), in: raw) {
                    value = String(raw[valueRange])
                } else {
                    value = nil
                }
                pairs.append(KeyValue_t(key: key, value: value ?? ""))
            }
        }
        return pairs
    }
}
