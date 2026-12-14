//
//  FlattenNestedStacks.swift
//  SwiftFormat
//
//  Created by Miguel Jimenez on 2026-12-14.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    /// Merge a SwiftUI stack into a parent stack of the same kind when the inner stack adds nothing
    static let flattenNestedStacks = FormatRule(
        help: """
        Merge a nested SwiftUI stack into its parent stack of the same kind when both use
        the same alignment and explicit spacing, and the inner stack has no modifiers.
        """,
        disabledByDefault: true
    ) { formatter in
        formatter.forEachToken(where: { ["VStack", "HStack", "ZStack"].contains($0.string) }) { i, token in
            guard token.isIdentifier,
                  let outerStack = formatter.parseStack(at: i),
                  let children = outerStack.children
            else { return }

            // Work backwards so that the indices of earlier children remain valid
            var childCount = children.count
            for child in children.reversed() {
                guard formatter.tokens[child.lowerBound] == token,
                      let innerStack = formatter.parseStack(at: child.lowerBound),
                      innerStack.closureRange.upperBound == child.upperBound,
                      innerStack.arguments == outerStack.arguments,
                      let innerChildren = innerStack.children,
                      childCount - 1 + innerChildren.count <= 10
                else { continue }

                formatter.removeStackWrapper(innerStack, startIndex: child.lowerBound)
                childCount += innerChildren.count - 1
            }
        }
    } examples: {
        """
        ```diff
          VStack(spacing: 8) {
        -     VStack(spacing: 8) {
        -         Title()
        -         Subtitle()
        -     }
        +     Title()
        +     Subtitle()
              Body()
          }
        ```
        """
    }
}

extension Formatter {
    /// A SwiftUI `VStack`, `HStack` or `ZStack` with a trailing content closure
    struct StackCall {
        /// The `alignment` and `spacing` argument values, keyed by label
        let arguments: [String: String]
        /// The range of the content closure, including braces
        let closureRange: ClosedRange<Int>
        /// The range of each child view, or nil if the content can't be safely parsed
        let children: [ClosedRange<Int>]?
    }

    /// Parses a stack like `VStack(alignment: .leading, spacing: 8) { ... }`.
    /// Returns nil for stacks using the default spacing, since SwiftUI computes the
    /// spacing between each pair of adjacent views individually in that case.
    func parseStack(at index: Int) -> StackCall? {
        guard tokens[index].isIdentifier,
              last(.nonSpaceOrCommentOrLinebreak, before: index) != .operator(".", .infix),
              let parenIndex = self.index(of: .nonSpaceOrCommentOrLinebreak, after: index),
              tokens[parenIndex] == .startOfScope("(")
        else { return nil }

        var callArguments = parseFunctionCallArguments(startOfScope: parenIndex)
        guard let closure = callArguments.popLast(),
              closure.label == nil,
              tokens[closure.valueRange.lowerBound] == .startOfScope("{")
        else { return nil }

        var arguments = ["alignment": ".center"]
        for argument in callArguments {
            guard let label = argument.label, ["alignment", "spacing"].contains(label) else { return nil }
            arguments[label] = argument.value
        }

        // ZStack has no spacing, but V/HStacks need explicit spacing to be merged
        guard tokens[index].string == "ZStack" || arguments["spacing"] != nil else { return nil }

        return StackCall(
            arguments: arguments,
            closureRange: closure.valueRange,
            children: viewBuilderChildren(in: closure.valueRange)
        )
    }

    /// The range of each top-level view in the given view builder closure,
    /// or nil if the closure contains anything other than view expressions.
    func viewBuilderChildren(in closureRange: ClosedRange<Int>) -> [ClosedRange<Int>]? {
        var children = [ClosedRange<Int>]()
        var index = closureRange.lowerBound
        while let startIndex = self.index(of: .nonSpaceOrCommentOrLinebreak, after: index),
              startIndex < closureRange.upperBound
        {
            guard let expressionRange = parseExpressionRange(startingAt: startIndex, allowConditionalExpressions: true),
                  expressionRange.upperBound < closureRange.upperBound
            else { return nil }

            children.append(expressionRange)
            index = expressionRange.upperBound
        }
        return children.isEmpty ? nil : children
    }

    /// Removes the stack call and braces surrounding the stack's content
    func removeStackWrapper(_ stack: StackCall, startIndex: Int) {
        let closingBrace = stack.closureRange.upperBound
        let openingBrace = stack.closureRange.lowerBound

        if let lastContentIndex = index(of: .nonSpaceOrLinebreak, before: closingBrace) {
            removeTokens(in: lastContentIndex + 1 ... closingBrace)
        }

        if let firstContentIndex = index(of: .nonSpaceOrLinebreak, after: openingBrace) {
            removeTokens(in: startIndex ..< firstContentIndex)
        }
    }
}
