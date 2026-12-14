//
//  ConditionalModifier.swift
//  SwiftFormat
//
//  Created by Miguel Jimenez on 2026-12-14.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    /// Folds an `if` / `else` that builds the same SwiftUI view in both branches
    /// into a single view with a conditional modifier argument
    static let conditionalModifier = FormatRule(
        help: """
        Fold an `if` / `else` that builds the same SwiftUI view in both branches into a single view \
        with a ternary modifier argument, which keeps the view's identity stable.
        """,
        disabledByDefault: true
    ) { formatter in
        guard formatter.hasImport("SwiftUI") else { return }

        formatter.forEach(.keyword("if")) { ifIndex, _ in
            guard let fold = formatter.parseConditionalModifierFold(ifIndex: ifIndex) else { return }
            formatter.applyConditionalModifierFold(fold, ifIndex: ifIndex)
        }
    } examples: {
        """
        ```diff
        - if isSelected {
        -     Text(title)
        -         .foregroundStyle(Color.accentColor)
        - } else {
        -     Text(title)
        -         .foregroundStyle(Color.secondary)
        - }
        + Text(title)
        +     .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
        ```

        When one branch adds a modifier that has an identity value, the modifier is applied in both:

        ```diff
        - if isCompact {
        -     Image(systemName: "star")
        -         .padding(8)
        - } else {
        -     Image(systemName: "star")
        - }
        + Image(systemName: "star")
        +     .padding(isCompact ? 8 : 0)
        ```

        ```diff
        - if isHighlighted {
        -     Text(title).bold()
        - } else {
        -     Text(title)
        - }
        + Text(title).bold(isHighlighted)
        ```
        """
    }
}

extension Formatter {
    /// An `if` / `else` statement that can be folded into one of its branches
    struct ConditionalModifierFold {
        /// The range of the `if` / `else` statement
        let statementRange: ClosedRange<Int>
        /// The range of the branch expression that is kept
        let keptExpression: ClosedRange<Int>
        /// The range within the kept expression to replace
        let replacedRange: ClosedRange<Int>
        /// The source code to insert in place of `replacedRange`
        let replacement: String
    }

    /// Modifiers that have no effect when passed the given identity value.
    /// Keyed by the modifier signature, the identity replaces the last argument.
    static let conditionalModifierIdentities: [String: (identity: String, requiresNumberLiteral: Bool)] = [
        // `padding(_:)` also accepts `EdgeInsets`, which isn't compatible with a `0` literal
        "padding(_:)": ("0", true),
        "padding(_:_:)": ("0", false),
        "opacity(_:)": ("1", false),
        // `scaleEffect(_:)` also accepts `CGSize`, which isn't compatible with a `1` literal
        "scaleEffect(_:)": ("1", true),
        "blur(radius:)": ("0", false),
        "offset(x:)": ("0", false),
        "offset(y:)": ("0", false),
        "rotationEffect(_:)": ("Angle.zero", false),
        "hueRotation(_:)": ("Angle.zero", false),
        "saturation(_:)": ("1", false),
        "contrast(_:)": ("1", false),
        "brightness(_:)": ("0", false),
        "grayscale(_:)": ("0", false),
        "zIndex(_:)": ("0", false),
        "cornerRadius(_:)": ("0", false),
        "disabled(_:)": ("false", false),
        "allowsHitTesting(_:)": ("true", false),
        // These take an `isActive: Bool = true` argument, so `bold()` is equivalent to `bold(true)`
        "bold(_:)": ("false", false),
        "italic(_:)": ("false", false),
        "underline(_:)": ("false", false),
        "strikethrough(_:)": ("false", false),
        "monospaced(_:)": ("false", false),
    ]

    /// Parses an `if` / `else` statement whose two branches build the same view,
    /// either differing in a single argument, or with one branch adding a modifier
    /// that has an identity value.
    func parseConditionalModifierFold(ifIndex: Int) -> ConditionalModifierFold? {
        let branches = ifStatementBranches(at: ifIndex)
        guard branches.count == 2,
              last(.nonSpaceOrCommentOrLinebreak, before: ifIndex) != .keyword("else"),
              let elseIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: branches[0].endOfBranch),
              next(.nonSpaceOrCommentOrLinebreak, after: elseIndex) == .startOfScope("{"),
              !tokens[ifIndex ... branches[1].endOfBranch].contains(where: {
                  // Transitions and matched geometry effects animate the switch between branches,
                  // which would no longer happen with a single view
                  $0.isComment || [.identifier("transition"), .identifier("matchedGeometryEffect")].contains($0)
              }),
              let condition = conditionalModifierCondition(ifIndex: ifIndex, startOfBody: branches[0].startOfBranch),
              let first = singleExpression(inBranch: branches[0]),
              let second = singleExpression(inBranch: branches[1])
        else { return nil }

        let firstTokens = first.filter { !tokens[$0].isSpaceOrLinebreak }
        let secondTokens = second.filter { !tokens[$0].isSpaceOrLinebreak }
        let prefixCount = zip(firstTokens, secondTokens).prefix { tokens[$0] == tokens[$1] }.count
        let suffixCount = min(
            zip(firstTokens.reversed(), secondTokens.reversed()).prefix { tokens[$0] == tokens[$1] }.count,
            min(firstTokens.count, secondTokens.count) - prefixCount
        )
        let firstDiff = firstTokens[prefixCount ..< firstTokens.count - suffixCount]
        let secondDiff = secondTokens[prefixCount ..< secondTokens.count - suffixCount]
        let statementRange = ifIndex ... branches[1].endOfBranch

        switch (firstDiff.isEmpty, secondDiff.isEmpty) {
        case (false, false):
            // Both branches differ in the value of the same argument
            guard let firstValue = differingArgumentValue(firstDiff, in: firstTokens, branch: branches[0]),
                  let secondValue = differingArgumentValue(secondDiff, in: secondTokens, branch: branches[1]),
                  firstValue.position == secondValue.position,
                  firstTokens.count - firstValue.endPosition == secondTokens.count - secondValue.endPosition,
                  // Ternaries where both sides are implicit members (`.red : .blue`) often fail to type-check
                  !(tokens[firstValue.range.lowerBound].isOperator(".")
                      && tokens[secondValue.range.lowerBound].isOperator("."))
            else { return nil }

            return ConditionalModifierFold(
                statementRange: statementRange,
                keptExpression: first,
                replacedRange: firstValue.range,
                replacement: ternary(condition, tokens[firstValue.range].string, tokens[secondValue.range].string)
            )

        case (false, true), (true, false):
            // One branch adds a modifier, which we apply in both branches using its identity value
            let isFirstBranch = secondDiff.isEmpty
            var (diff, branch, expression) = isFirstBranch
                ? (firstDiff, branches[0], first)
                : (secondDiff, branches[1], second)

            // The shared prefix may have consumed the modifier's leading `.`,
            // e.g. `.padding(8).background(…)` diffed against `.background(…)`
            let diffTokens = isFirstBranch ? firstTokens : secondTokens
            if let lastIndex = diff.last, tokens[lastIndex] == .operator(".", .infix), prefixCount > 0 {
                diff = diffTokens[(prefixCount - 1) ..< (diff.endIndex - 1)]
            }

            guard let modifier = identityModifier(diff, branch: branch) else { return nil }
            let replacement = isFirstBranch
                ? ternary(condition, modifier.value, modifier.identity)
                : ternary(condition, modifier.identity, modifier.value)

            return ConditionalModifierFold(
                statementRange: statementRange,
                keptExpression: expression,
                replacedRange: modifier.range,
                replacement: modifier.argumentsPrefix + replacement + modifier.argumentsSuffix
            )

        case (true, true):
            return nil
        }
    }

    /// Replaces the `if` / `else` statement with the kept branch expression
    func applyConditionalModifierFold(_ fold: ConditionalModifierFold, ifIndex: Int) {
        let oldIndent = currentIndentForLine(at: fold.keptExpression.lowerBound)
        let newIndent = currentIndentForLine(at: ifIndex)

        removeTokens(in: (fold.keptExpression.upperBound + 1) ... fold.statementRange.upperBound)

        let replacementTokens = tokenize(fold.replacement)
        replaceTokens(in: fold.replacedRange, with: replacementTokens)
        let keptEnd = fold.keptExpression.upperBound + replacementTokens.count - fold.replacedRange.count

        // Outdent the wrapped lines of the kept expression to match the `if` statement
        if oldIndent != newIndent {
            var linebreaks = [Int]()
            var searchStart = fold.keptExpression.lowerBound
            while let linebreak = index(of: .linebreak, in: searchStart ..< keptEnd) {
                linebreaks.append(linebreak)
                searchStart = linebreak + 1
            }
            for linebreak in linebreaks.reversed() {
                guard case let .space(lineIndent)? = token(at: linebreak + 1), lineIndent.hasPrefix(oldIndent) else { continue }
                let indent = newIndent + lineIndent.dropFirst(oldIndent.count)
                if indent.isEmpty {
                    removeToken(at: linebreak + 1)
                } else {
                    replaceToken(at: linebreak + 1, with: .space(indent))
                }
            }
        }

        removeTokens(in: ifIndex ..< fold.keptExpression.lowerBound)
    }

    /// The source of a simple boolean `if` condition that can be used in a ternary
    func conditionalModifierCondition(ifIndex: Int, startOfBody: Int) -> String? {
        guard let start = index(of: .nonSpaceOrCommentOrLinebreak, after: ifIndex),
              let end = index(of: .nonSpaceOrCommentOrLinebreak, before: startOfBody),
              start <= end
        else { return nil }

        // Exclude `if let`, `if case`, `#available`, multiple clauses, and nested ternaries
        let range = start ... end
        guard !tokens[range].contains(where: {
            $0.isKeyword || $0.isLinebreak || $0 == .delimiter(",") || $0 == .operator("?", .infix)
        }) else { return nil }

        return tokens[range].string
    }

    /// The range of the single expression that makes up the given branch body, if any
    func singleExpression(inBranch branch: ConditionalBranch) -> ClosedRange<Int>? {
        guard let start = index(of: .nonSpaceOrCommentOrLinebreak, after: branch.startOfBranch),
              let range = parseExpressionRange(startingAt: start),
              index(of: .nonSpaceOrCommentOrLinebreak, after: range.upperBound) == branch.endOfBranch
        else { return nil }
        return range
    }

    /// Finds the function call argument value that contains the given differing tokens.
    /// Returns the value range and the positions of its first and last token in `expressionTokens`.
    func differingArgumentValue(
        _ diff: ArraySlice<Int>,
        in expressionTokens: [Int],
        branch: ConditionalBranch
    ) -> (range: ClosedRange<Int>, position: Int, endPosition: Int)? {
        guard let firstIndex = diff.first, let lastIndex = diff.last else { return nil }

        var scope = startOfScope(at: firstIndex)
        while let scopeIndex = scope, tokens[scopeIndex].isStringDelimiter {
            scope = startOfScope(at: scopeIndex)
        }

        guard let startOfArguments = scope,
              tokens[startOfArguments] == .startOfScope("("),
              isOutsideOfClosures(startOfArguments, inBranch: branch),
              let argument = parseFunctionCallArguments(startOfScope: startOfArguments).first(where: {
                  $0.valueRange.contains(firstIndex) && $0.valueRange.contains(lastIndex)
              }),
              !tokens[argument.valueRange].contains(where: { $0.isLinebreak || $0 == .operator("?", .infix) }),
              let position = expressionTokens.firstIndex(of: argument.valueRange.lowerBound),
              let endPosition = expressionTokens.firstIndex(of: argument.valueRange.upperBound)
        else { return nil }

        return (argument.valueRange, position, endPosition)
    }

    /// Parses the given differing tokens as a single modifier call like `.padding(8)`
    /// whose argument has a known identity value.
    func identityModifier(
        _ diff: ArraySlice<Int>,
        branch: ConditionalBranch
    ) -> (range: ClosedRange<Int>, value: String, identity: String, argumentsPrefix: String, argumentsSuffix: String)? {
        guard diff.count >= 4,
              let dotIndex = diff.first,
              tokens[dotIndex] == .operator(".", .infix),
              case let .identifier(name) = tokens[diff[diff.startIndex + 1]],
              case let startOfArguments = diff[diff.startIndex + 2],
              tokens[startOfArguments] == .startOfScope("("),
              endOfScope(at: startOfArguments) == diff.last,
              isOutsideOfClosures(dotIndex, inBranch: branch),
              next(.nonSpaceOrCommentOrLinebreak, after: diff[diff.endIndex - 1]) != .startOfScope("{")
        else { return nil }

        let arguments = parseFunctionCallArguments(startOfScope: startOfArguments)
        guard !arguments.contains(where: { tokens[$0.valueRange].contains(where: \.isLinebreak) }) else { return nil }

        // `bold()` is equivalent to `bold(true)`
        let signatureLabels = arguments.isEmpty ? ["_"] : arguments.map { $0.label ?? "_" }
        let signature = name + "(" + signatureLabels.map { $0 + ":" }.joined() + ")"
        guard let (identity, requiresNumberLiteral) = Formatter.conditionalModifierIdentities[signature] else { return nil }

        guard let lastArgument = arguments.last else {
            return (startOfArguments ... diff[diff.endIndex - 1], "true", identity, "(", ")")
        }

        if requiresNumberLiteral {
            guard lastArgument.valueRange.count == 1, tokens[lastArgument.valueRange.lowerBound].isNumber else { return nil }
        }

        return (lastArgument.valueRange, lastArgument.value, identity, "", "")
    }

    /// Whether the given index is in the branch body, not nested inside of a closure
    func isOutsideOfClosures(_ index: Int, inBranch branch: ConditionalBranch) -> Bool {
        var scope = startOfScope(at: index)
        while let scopeIndex = scope, scopeIndex != branch.startOfBranch {
            guard [.startOfScope("("), .startOfScope("[")].contains(tokens[scopeIndex]) else { return false }
            scope = startOfScope(at: scopeIndex)
        }
        return scope == branch.startOfBranch
    }

    /// A ternary expression, simplified if both values are boolean literals
    func ternary(_ condition: String, _ trueValue: String, _ falseValue: String) -> String {
        switch (trueValue, falseValue) {
        case ("true", "false"):
            return condition
        case ("false", "true"):
            let conditionTokens = tokenize(condition)
            if conditionTokens.allSatisfy({ $0.isIdentifier || $0 == .operator(".", .infix) }) {
                return "!" + condition
            } else if conditionTokens.first == .operator("!", .prefix),
                      conditionTokens.dropFirst().allSatisfy({ $0.isIdentifier || $0 == .operator(".", .infix) })
            {
                return String(condition.dropFirst())
            }
            return "!(\(condition))"
        default:
            return "\(condition) ? \(trueValue) : \(falseValue)"
        }
    }
}
