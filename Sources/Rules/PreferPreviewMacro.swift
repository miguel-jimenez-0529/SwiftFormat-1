//
//  PreferPreviewMacro.swift
//  SwiftFormat
//
//  Created by Miguel Jimenez on 2026-12-14.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    /// Replaces simple `PreviewProvider` types with the `#Preview` macro
    static let preferPreviewMacro = FormatRule(
        help: "Replace SwiftUI `PreviewProvider` types with the `#Preview` macro.",
        disabledByDefault: true
    ) { formatter in
        // The `#Preview` macro requires Swift 5.9 (Xcode 15)
        guard formatter.options.swiftVersion >= "5.9" else { return }

        // Keep the declarations alive while converting, since each `parent` is a weak reference
        let declarations = formatter.parseDeclarations()
        var previewProviders = [TypeDeclaration]()
        declarations.forEachRecursiveDeclaration { declaration in
            if let typeDeclaration = declaration.asTypeDeclaration,
               typeDeclaration.conformances.contains(where: { $0.conformance.string == "PreviewProvider" })
            {
                previewProviders.append(typeDeclaration)
            }
        }

        for previewProvider in previewProviders.reversed() {
            formatter.convertToPreviewMacro(previewProvider)
        }
    } examples: {
        """
        ```diff
        - struct ProfileView_Previews: PreviewProvider {
        -     static var previews: some View {
        -         ProfileView(user: .mock)
        -             .previewDisplayName("Logged in")
        -     }
        - }
        + #Preview("Logged in") {
        +     ProfileView(user: .mock)
        + }
        ```
        """
    }
}

extension Formatter {
    /// Converts the given `PreviewProvider` type to a `#Preview` macro, if it is simple enough
    /// to be converted without changing how the preview is rendered.
    func convertToPreviewMacro(_ previewProvider: TypeDeclaration) {
        // `#Preview` can't carry attributes, generics, other conformances or a public ACL,
        // and must be declared at file scope.
        guard previewProvider.keyword == "struct",
              previewProvider.conformances.count == 1,
              previewProvider.genericParameters == nil,
              previewProvider.modifiers.allSatisfy(["private", "fileprivate", "internal"].contains),
              previewProvider.parentDeclarations.allSatisfy({ $0.keyword == "#if" }),
              previewProvider.body.count == 1,
              let previews = previewProvider.body.first,
              previews.keyword == "var",
              previews.name == "previews",
              previews.hasModifier("static"),
              previews.modifiers.allSatisfy(["static", "@ViewBuilder", "private", "fileprivate", "internal", "public"].contains),
              let bodyScope = previews.parsePropertyDeclaration()?.body?.scopeRange,
              let endOfType = endOfScope(at: previewProvider.openBraceIndex)
        else { return }

        let startOfType = previewProvider.startOfModifiersIndex(includingAttributes: true)

        // Don't remove any comments outside of the `previews` body
        guard !tokens[startOfType ..< bodyScope.lowerBound].contains(where: \.isComment),
              !tokens[bodyScope.upperBound ... endOfType].contains(where: \.isComment)
        else { return }

        // `PreviewProvider` renders each child of a top-level `Group`, `ForEach` or multi-view body
        // as a separate preview, but `#Preview` doesn't, so only convert bodies with a single view.
        guard scopeBodyIsSingleExpression(at: bodyScope.lowerBound),
              let firstBodyToken = index(of: .nonSpaceOrCommentOrLinebreak, after: bodyScope.lowerBound),
              ![.identifier("Group"), .identifier("ForEach"), .identifier("get")].contains(tokens[firstBodyToken])
        else { return }

        // A trailing `.previewDisplayName("...")` becomes the macro's name.
        // Any other preview modifier (layout, device, context, etc.) can't be represented.
        var displayName: (nameTokens: [Token], removalRange: ClosedRange<Int>)?
        for modifierIndex in previewModifierIndices(in: bodyScope) {
            guard displayName == nil,
                  let parsedDisplayName = parsePreviewDisplayName(at: modifierIndex, endOfBody: bodyScope.upperBound)
            else { return }
            displayName = parsedDisplayName
        }

        // Apply changes from bottom to top so the earlier indices stay valid
        removeTokens(in: bodyScope.upperBound + 1 ... endOfType)

        if let displayName {
            removeTokens(in: displayName.removalRange)
        }

        var macroTokens: [Token] = [.keyword("#Preview")]
        if let displayName {
            macroTokens += [.startOfScope("(")] + displayName.nameTokens + [.endOfScope(")")]
        }
        replaceTokens(in: startOfType ..< bodyScope.lowerBound, with: macroTokens + [.space(" ")])
    }

    /// Indices of member accesses like `.previewLayout` within the given scope.
    func previewModifierIndices(in scope: ClosedRange<Int>) -> [Int] {
        scope.filter { i in
            guard case let .identifier(name) = tokens[i], name.hasPrefix("preview"),
                  let dotIndex = index(of: .nonSpaceOrCommentOrLinebreak, before: i)
            else { return false }
            return tokens[dotIndex].isOperator(".")
        }
    }

    /// Parses a `.previewDisplayName("Name")` modifier at the end of the `previews` body,
    /// returning the name's string literal tokens and the range of tokens to remove.
    func parsePreviewDisplayName(at index: Int, endOfBody: Int) -> (nameTokens: [Token], removalRange: ClosedRange<Int>)? {
        guard tokens[index] == .identifier("previewDisplayName"),
              let dotIndex = self.index(of: .nonSpaceOrCommentOrLinebreak, before: index),
              let endOfPreviousExpression = self.index(of: .nonSpaceOrLinebreak, before: dotIndex),
              let openParen = self.index(of: .nonSpaceOrCommentOrLinebreak, after: index, if: { $0 == .startOfScope("(") }),
              let closeParen = endOfScope(at: openParen),
              self.index(of: .nonSpaceOrCommentOrLinebreak, after: closeParen) == endOfBody
        else { return nil }

        // Only a plain string literal can be moved, e.g. not a variable or an interpolated string
        let nameTokens = Array(tokens[openParen + 1 ..< closeParen])
        guard nameTokens.count == 3,
              nameTokens.first == .startOfScope("\""),
              nameTokens.last == .endOfScope("\"")
        else { return nil }

        return (nameTokens, endOfPreviousExpression + 1 ... closeParen)
    }
}
