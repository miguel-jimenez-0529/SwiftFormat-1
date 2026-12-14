//
//  RedundantSwiftUIFrameAlignment.swift
//  SwiftFormat
//
//  Created by Miguel Jimenez on 2026-12-14.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    /// Remove redundant `alignment: .center` arguments from SwiftUI `frame` modifiers
    static let redundantSwiftUIFrameAlignment = FormatRule(
        help: "Remove redundant `alignment: .center` argument from SwiftUI `frame` modifiers.",
        disabledByDefault: true
    ) { formatter in
        formatter.forEach(.identifier("frame")) { frameIndex, _ in
            guard let alignmentRange = formatter.redundantFrameAlignmentRange(frameIndex: frameIndex) else { return }
            formatter.removeTokens(in: alignmentRange)
        }
    } examples: {
        """
        ```diff
        - Text("Hello").frame(width: 100, alignment: .center)
        + Text("Hello").frame(width: 100)

        - Color.red.frame(maxWidth: .infinity, alignment: .center)
        + Color.red.frame(maxWidth: .infinity)
        ```
        """
    }
}

extension Formatter {
    /// For a `.frame(...)` modifier call with an `alignment: .center` argument,
    /// returns the token range to remove, from the end of the preceding argument
    /// through the end of the alignment value.
    func redundantFrameAlignmentRange(frameIndex: Int) -> ClosedRange<Int>? {
        guard let dotIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: frameIndex),
              tokens[dotIndex] == .operator(".", .infix),
              let openParenIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: frameIndex),
              tokens[openParenIndex] == .startOfScope("(")
        else { return nil }

        // `alignment` is always the last parameter of `frame`, and must not be the only
        // argument (calling `frame()` with no arguments is deprecated).
        let arguments = parseFunctionCallArguments(startOfScope: openParenIndex)
        guard arguments.count >= 2,
              let alignment = arguments.last,
              alignment.label == "alignment",
              [".center", "Alignment.center"].contains(alignment.value)
        else { return nil }

        let previousArgument = arguments[arguments.count - 2]
        let range = (previousArgument.valueRange.upperBound + 1) ... alignment.valueRange.upperBound

        // Preserve any comments rather than removing them
        guard !tokens[range].contains(where: \.isComment) else { return nil }
        return range
    }
}
