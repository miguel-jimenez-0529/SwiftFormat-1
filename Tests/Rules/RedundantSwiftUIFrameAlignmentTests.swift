//
//  RedundantSwiftUIFrameAlignmentTests.swift
//  SwiftFormatTests
//
//  Created by Miguel Jimenez on 2026-12-14.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class RedundantSwiftUIFrameAlignmentTests: XCTestCase {
    func testRemovesCenterAlignment() {
        let input = """
        Text("Hello").frame(width: 100, alignment: .center)
        """
        let output = """
        Text("Hello").frame(width: 100)
        """
        testFormatting(for: input, output, rule: .redundantSwiftUIFrameAlignment)
    }

    func testRemovesExplicitlyTypedCenterAlignment() {
        let input = """
        Text("Hello").frame(maxWidth: .infinity, maxHeight: .infinity, alignment: Alignment.center)
        """
        let output = """
        Text("Hello").frame(maxWidth: .infinity, maxHeight: .infinity)
        """
        testFormatting(for: input, output, rule: .redundantSwiftUIFrameAlignment)
    }

    func testRemovesCenterAlignmentInChainedModifiers() {
        let input = """
        struct MyView: View {
            var body: some View {
                Text("Hello")
                    .padding()
                    .frame(width: 100, height: 50, alignment: .center)
                    .background(Color.red)
            }
        }
        """
        let output = """
        struct MyView: View {
            var body: some View {
                Text("Hello")
                    .padding()
                    .frame(width: 100, height: 50)
                    .background(Color.red)
            }
        }
        """
        testFormatting(for: input, output, rule: .redundantSwiftUIFrameAlignment)
    }

    func testRemovesCenterAlignmentFromMultilineFrame() {
        let input = """
        Text("Hello")
            .frame(
                minWidth: 100,
                maxWidth: .infinity,
                alignment: .center
            )
        """
        let output = """
        Text("Hello")
            .frame(
                minWidth: 100,
                maxWidth: .infinity
            )
        """
        testFormatting(for: input, output, rule: .redundantSwiftUIFrameAlignment)
    }

    func testPreservesNonCenterAlignment() {
        let input = """
        Text("Hello").frame(width: 100, alignment: .leading)
        """
        testFormatting(for: input, rule: .redundantSwiftUIFrameAlignment)
    }

    func testPreservesAlignmentWhenOnlyArgument() {
        let input = """
        Text("Hello").frame(alignment: .center)
        """
        testFormatting(for: input, rule: .redundantSwiftUIFrameAlignment)
    }

    func testPreservesAlignmentWithComment() {
        let input = """
        Text("Hello").frame(
            width: 100, // fixed width
            alignment: .center
        )
        """
        testFormatting(for: input, rule: .redundantSwiftUIFrameAlignment)
    }

    func testPreservesNonMemberFrameCall() {
        let input = """
        let rect = frame(width: 100, alignment: .center)
        """
        testFormatting(for: input, rule: .redundantSwiftUIFrameAlignment)
    }
}
