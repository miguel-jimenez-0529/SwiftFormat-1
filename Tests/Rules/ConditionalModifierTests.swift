//
//  ConditionalModifierTests.swift
//  SwiftFormatTests
//
//  Created by Miguel Jimenez on 2026-12-14.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class ConditionalModifierTests: XCTestCase {
    func testFoldsDifferingModifierArgument() {
        let input = """
        import SwiftUI

        struct Row: View {
            var body: some View {
                if isSelected {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(Color.accentColor)
                } else {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(Color.secondary)
                }
            }
        }
        """
        let output = """
        import SwiftUI

        struct Row: View {
            var body: some View {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
            }
        }
        """
        testFormatting(for: input, output, rule: .conditionalModifier)
    }

    func testFoldsDifferingInitializerArgument() {
        let input = """
        import SwiftUI

        var body: some View {
            if isOn {
                Image(systemName: "star.fill").padding(4)
            } else {
                Image(systemName: "star").padding(4)
            }
        }
        """
        let output = """
        import SwiftUI

        var body: some View {
            Image(systemName: isOn ? "star.fill" : "star").padding(4)
        }
        """
        testFormatting(for: input, output, rule: .conditionalModifier)
    }

    func testFoldsWhenOneSideIsImplicitMember() {
        let input = """
        import SwiftUI

        var body: some View {
            if isError {
                Text(message).foregroundStyle(.red)
            } else {
                Text(message).foregroundStyle(Color.primary)
            }
        }
        """
        let output = """
        import SwiftUI

        var body: some View {
            Text(message).foregroundStyle(isError ? .red : Color.primary)
        }
        """
        testFormatting(for: input, output, rule: .conditionalModifier)
    }

    func testDoesNotFoldWhenBothSidesAreImplicitMembers() {
        let input = """
        import SwiftUI

        var body: some View {
            if isError {
                Text(message).foregroundStyle(.red)
            } else {
                Text(message).foregroundStyle(.blue)
            }
        }
        """
        testFormatting(for: input, rule: .conditionalModifier)
    }

    func testDoesNotFoldDifferentViews() {
        let input = """
        import SwiftUI

        var body: some View {
            if isError {
                Text(message).padding(8)
            } else {
                Label(message, systemImage: "info").padding(8)
            }
        }
        """
        testFormatting(for: input, rule: .conditionalModifier)
    }

    func testDoesNotFoldMultipleDifferences() {
        let input = """
        import SwiftUI

        var body: some View {
            if isError {
                Text(message).padding(8).opacity(0.5)
            } else {
                Text(message).padding(4).opacity(1)
            }
        }
        """
        testFormatting(for: input, rule: .conditionalModifier)
    }

    func testDoesNotFoldDifferentArgumentLabels() {
        let input = """
        import SwiftUI

        var body: some View {
            if isCustom {
                Image("star")
            } else {
                Image(systemName: "star")
            }
        }
        """
        testFormatting(for: input, rule: .conditionalModifier)
    }

    func testDoesNotFoldInsideClosure() {
        let input = """
        import SwiftUI

        var body: some View {
            if isSelected {
                Button("Save") { save(1) }
            } else {
                Button("Save") { save(2) }
            }
        }
        """
        testFormatting(for: input, rule: .conditionalModifier)
    }

    func testDoesNotFoldIfLetOrElseIf() {
        let input = """
        import SwiftUI

        var body: some View {
            if let title {
                Text(title).padding(8)
            } else {
                Text(title).padding(4)
            }
            if isA {
                Text(title).padding(8)
            } else if isB {
                Text(title).padding(4)
            } else {
                Text(title).padding(2)
            }
        }
        """
        testFormatting(for: input, rule: .conditionalModifier)
    }

    func testDoesNotFoldIfWithoutElse() {
        let input = """
        import SwiftUI

        var body: some View {
            if isVisible {
                Text(title).padding(8)
            }
        }
        """
        testFormatting(for: input, rule: .conditionalModifier)
    }

    func testDoesNotFoldWithComments() {
        let input = """
        import SwiftUI

        var body: some View {
            if isSelected {
                // Selected
                Text(title).foregroundStyle(Color.accentColor)
            } else {
                Text(title).foregroundStyle(Color.secondary)
            }
        }
        """
        testFormatting(for: input, rule: .conditionalModifier)
    }

    func testDoesNotFoldWithoutSwiftUIImport() {
        let input = """
        if isSelected {
            Text(title).foregroundStyle(Color.accentColor)
        } else {
            Text(title).foregroundStyle(Color.secondary)
        }
        """
        testFormatting(for: input, rule: .conditionalModifier)
    }

    func testAddsIdentityPadding() {
        let input = """
        import SwiftUI

        var body: some View {
            if isCompact {
                Image(systemName: "star")
                    .padding(8)
                    .background(Color.yellow)
            } else {
                Image(systemName: "star")
                    .background(Color.yellow)
            }
        }
        """
        let output = """
        import SwiftUI

        var body: some View {
            Image(systemName: "star")
                .padding(isCompact ? 8 : 0)
                .background(Color.yellow)
        }
        """
        testFormatting(for: input, output, rule: .conditionalModifier)
    }

    func testAddsIdentityValueInElseBranch() {
        let input = """
        import SwiftUI

        var body: some View {
            if isEnabled {
                Text(title)
            } else {
                Text(title).opacity(0.5)
            }
        }
        """
        let output = """
        import SwiftUI

        var body: some View {
            Text(title).opacity(isEnabled ? 1 : 0.5)
        }
        """
        testFormatting(for: input, output, rule: .conditionalModifier)
    }

    func testAddsIdentityEdgePadding() {
        let input = """
        import SwiftUI

        var body: some View {
            if isInset {
                content.padding(.horizontal, spacing)
            } else {
                content
            }
        }
        """
        let output = """
        import SwiftUI

        var body: some View {
            content.padding(.horizontal, isInset ? spacing : 0)
        }
        """
        testFormatting(for: input, output, rule: .conditionalModifier)
    }

    func testAddsBooleanModifier() {
        let input = """
        import SwiftUI

        var body: some View {
            if isHighlighted {
                Text(title).bold()
            } else {
                Text(title)
            }
            if isLoading {
                Text(title)
            } else {
                Text(title).disabled(true)
            }
            if isInteractive {
                Text(title)
            } else {
                Text(title).allowsHitTesting(false)
            }
        }
        """
        let output = """
        import SwiftUI

        var body: some View {
            Text(title).bold(isHighlighted)
            Text(title).disabled(!isLoading)
            Text(title).allowsHitTesting(isInteractive)
        }
        """
        testFormatting(for: input, output, rule: .conditionalModifier)
    }

    func testNegatesComplexCondition() {
        let input = """
        import SwiftUI

        var body: some View {
            if isA && isB {
                Text(title)
            } else {
                Text(title).bold()
            }
        }
        """
        let output = """
        import SwiftUI

        var body: some View {
            Text(title).bold(!(isA && isB))
        }
        """
        testFormatting(for: input, output, rule: .conditionalModifier)
    }

    func testAddsIdentityRotation() {
        let input = """
        import SwiftUI

        var body: some View {
            if isExpanded {
                Image(systemName: "chevron.right").rotationEffect(.degrees(90))
            } else {
                Image(systemName: "chevron.right")
            }
        }
        """
        let output = """
        import SwiftUI

        var body: some View {
            Image(systemName: "chevron.right").rotationEffect(isExpanded ? .degrees(90) : Angle.zero)
        }
        """
        testFormatting(for: input, output, rule: .conditionalModifier)
    }

    func testDoesNotAddModifierWithoutIdentity() {
        let input = """
        import SwiftUI

        var body: some View {
            if isSelected {
                Text(title).background(Color.blue)
            } else {
                Text(title)
            }
        }
        """
        testFormatting(for: input, rule: .conditionalModifier)
    }

    func testDoesNotAddPaddingWithNonLiteralUnlabeledArgument() {
        let input = """
        import SwiftUI

        var body: some View {
            if isInset {
                Text(title).padding(insets)
            } else {
                Text(title)
            }
        }
        """
        testFormatting(for: input, rule: .conditionalModifier)
    }

    func testDoesNotFoldBranchesWithTransitionsOrMatchedGeometry() {
        let input = """
        import SwiftUI

        var body: some View {
            if isExpanded {
                Circle()
                    .matchedGeometryEffect(id: "shape", in: namespace)
                    .frame(width: 200)
            } else {
                Circle()
                    .matchedGeometryEffect(id: "shape", in: namespace)
                    .frame(width: 50)
            }
            if isVisible {
                Text(title).transition(.opacity).padding(8)
            } else {
                Text(title).transition(.opacity)
            }
        }
        """
        testFormatting(for: input, rule: .conditionalModifier)
    }
}
