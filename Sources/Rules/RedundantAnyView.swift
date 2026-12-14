//
//  RedundantAnyView.swift
//  SwiftFormat
//
//  Created by Miguel Jimenez on 2026-12-14.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import Foundation

public extension FormatRule {
    /// Remove redundant AnyView type erasure in SwiftUI view builders
    static let redundantAnyView = FormatRule(
        help: "Remove redundant AnyView type erasure from views in a SwiftUI view builder.",
        disabledByDefault: true
    ) { formatter in
        var anyViewIndices = [Int]()

        formatter.parseDeclarations().forEachRecursiveDeclaration { declaration in
            guard let bodyScope = formatter.viewBuilderBodyScope(for: declaration),
                  let indices = formatter.redundantAnyViewIndices(inViewBuilderScope: bodyScope.lowerBound)
            else { return }

            anyViewIndices += indices
        }

        // Remove the wrappers from bottom to top so the remaining indices stay valid
        for anyViewIndex in anyViewIndices.sorted().reversed() {
            formatter.removeAnyViewWrapper(at: anyViewIndex)
        }
    } examples: {
        """
        ```diff
          struct MyView: View {
              var body: some View {
                  if isLoading {
        -             AnyView(ProgressView())
        +             ProgressView()
                  } else {
        -             AnyView(ContentView())
        +             ContentView()
                  }
              }
          }
        ```
        """
    }
}

extension Formatter {
    /// The `{ ... }` body scope of the given declaration, if it is a SwiftUI view builder
    /// returning `some View`: a View's `body` property, a ViewModifier's `body` function,
    /// or a property or function marked `@ViewBuilder`.
    func viewBuilderBodyScope(for declaration: Declaration) -> ClosedRange<Int>? {
        let bodyScope: ClosedRange<Int>?
        let returnType: TypeName?
        let isBodyMember: Bool

        if declaration.keyword == "var", let property = declaration.parsePropertyDeclaration() {
            bodyScope = property.body?.scopeRange
            returnType = property.type
            isBodyMember = property.identifier == "body" && isViewType(declaration.parentType)
        } else if declaration.keyword == "func",
                  let function = parseFunctionDeclaration(keywordIndex: declaration.keywordIndex)
        {
            bodyScope = function.bodyRange
            returnType = function.returnType
            isBodyMember = function.name == "body" && isViewModifierType(declaration.parentType)
        } else {
            return nil
        }

        // The wrapped views can only be unwrapped if the builder isn't required to produce an AnyView
        guard let bodyScope, returnType?.string == "some View",
              isBodyMember || indexOfViewBuilderAttribute(for: declaration) != nil
        else { return nil }

        return bodyScope
    }

    /// Finds the `AnyView` wrappers that can be removed from the statements of the given
    /// view builder scope, including inside of `if` and `switch` branches.
    /// Returns nil if the scope has a `return` statement, which disables the result builder,
    /// or contains a statement that can't be parsed.
    func redundantAnyViewIndices(inViewBuilderScope startOfScope: Int) -> [Int]? {
        guard let endOfScope = endOfScope(at: startOfScope) else { return nil }

        var anyViewIndices = [Int]()
        var statementIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: startOfScope)

        while let currentIndex = statementIndex, currentIndex < endOfScope {
            let endOfStatement: Int

            if let branches = conditionalBranches(at: currentIndex), let lastBranch = branches.last {
                for branch in branches {
                    guard let indices = redundantAnyViewIndices(inViewBuilderScope: branch.startOfBranch) else { return nil }
                    anyViewIndices += indices
                }
                endOfStatement = lastBranch.endOfBranch
            } else if ["let", "var"].contains(tokens[currentIndex].string),
                      let property = parsePropertyDeclaration(atIntroducerIndex: currentIndex)
            {
                endOfStatement = property.range.upperBound
            } else if tokens[currentIndex] != .keyword("return"),
                      let expressionRange = parseExpressionRange(startingAt: currentIndex)
            {
                if isRemovableAnyViewWrapper(at: currentIndex) {
                    anyViewIndices.append(currentIndex)
                }
                endOfStatement = expressionRange.upperBound
            } else {
                return nil
            }

            statementIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: endOfStatement)
        }

        return anyViewIndices
    }

    /// Whether the token at the given index is an `AnyView(view)` or `AnyView(erasing: view)`
    /// call whose wrapper can be removed without losing any comments.
    func isRemovableAnyViewWrapper(at anyViewIndex: Int) -> Bool {
        guard tokens[anyViewIndex] == .identifier("AnyView"),
              let wrappedViewRange = anyViewWrappedViewRange(at: anyViewIndex),
              let endOfParens = endOfScope(at: anyViewIndex + 1)
        else { return false }

        let startOfParens = anyViewIndex + 1
        let labelRange = startOfParens ..< wrappedViewRange.lowerBound
        let trailingRange = (wrappedViewRange.upperBound + 1) ..< endOfParens
        return !labelRange.contains(where: { tokens[$0].isComment })
            && !trailingRange.contains(where: { tokens[$0].isComment })
    }

    /// The range of the view wrapped by the `AnyView(...)` call at the given index
    func anyViewWrappedViewRange(at anyViewIndex: Int) -> ClosedRange<Int>? {
        guard token(at: anyViewIndex + 1) == .startOfScope("("),
              let endOfParens = endOfScope(at: anyViewIndex + 1),
              var startOfView = index(of: .nonSpaceOrCommentOrLinebreak, after: anyViewIndex + 1)
        else { return nil }

        if tokens[startOfView] == .identifier("erasing"),
           let colonIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: startOfView),
           tokens[colonIndex] == .delimiter(":"),
           let nextIndex = index(of: .nonSpaceOrCommentOrLinebreak, after: colonIndex)
        {
            startOfView = nextIndex
        }

        // The wrapped view must be the only argument
        guard startOfView < endOfParens,
              let viewRange = parseExpressionRange(startingAt: startOfView),
              index(of: .nonSpaceOrCommentOrLinebreak, after: viewRange.upperBound) == endOfParens
        else { return nil }

        return viewRange
    }

    /// Removes the `AnyView(` and `)` tokens surrounding the view wrapped at the given index
    func removeAnyViewWrapper(at anyViewIndex: Int) {
        guard let wrappedViewRange = anyViewWrappedViewRange(at: anyViewIndex),
              let endOfParens = endOfScope(at: anyViewIndex + 1)
        else { return }

        removeTokens(in: (wrappedViewRange.upperBound + 1) ... endOfParens)
        removeTokens(in: anyViewIndex ..< wrappedViewRange.lowerBound)
    }
}
