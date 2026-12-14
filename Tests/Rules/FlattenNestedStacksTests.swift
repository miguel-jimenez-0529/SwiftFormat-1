//
//  FlattenNestedStacksTests.swift
//  SwiftFormatTests
//
//  Created by Miguel Jimenez on 2026-12-14.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class FlattenNestedStacksTests: XCTestCase {
    func testFlattenNestedVStack() {
        let input = """
        VStack(spacing: 8) {
            VStack(spacing: 8) {
                Title()
                Subtitle()
            }
            Body()
        }
        """
        let output = """
        VStack(spacing: 8) {
            Title()
            Subtitle()
            Body()
        }
        """
        testFormatting(for: input, [output], rules: [.flattenNestedStacks, .indent])
    }

    func testFlattenNestedHStackWithAlignment() {
        let input = """
        HStack(alignment: .top, spacing: 4) {
            Icon()
            HStack(alignment: .top, spacing: 4) {
                Label()
                // Trailing detail
                Detail()
            }
        }
        """
        let output = """
        HStack(alignment: .top, spacing: 4) {
            Icon()
            Label()
            // Trailing detail
            Detail()
        }
        """
        testFormatting(for: input, [output], rules: [.flattenNestedStacks, .indent])
    }

    func testFlattenNestedZStack() {
        let input = """
        ZStack(alignment: .bottom) {
            Background()
            ZStack(alignment: .bottom) {
                Image()
                Caption()
            }
        }
        """
        let output = """
        ZStack(alignment: .bottom) {
            Background()
            Image()
            Caption()
        }
        """
        testFormatting(for: input, [output], rules: [.flattenNestedStacks, .indent])
    }

    func testFlattenMultipleNestedStacks() {
        let input = """
        VStack(spacing: 8) {
            VStack(spacing: 8) {
                A()
                B()
            }
            VStack(spacing: 8) {
                C()
            }
        }
        """
        let output = """
        VStack(spacing: 8) {
            A()
            B()
            C()
        }
        """
        testFormatting(for: input, [output], rules: [.flattenNestedStacks, .indent])
    }

    func testDefaultCenterAlignmentMatchesExplicitCenter() {
        let input = """
        VStack(alignment: .center, spacing: 8) {
            VStack(spacing: 8) {
                A()
                B()
            }
        }
        """
        let output = """
        VStack(alignment: .center, spacing: 8) {
            A()
            B()
        }
        """
        testFormatting(for: input, [output], rules: [.flattenNestedStacks, .indent])
    }

    func testKeepStacksWithDefaultSpacing() {
        let input = """
        VStack {
            VStack {
                Title()
                Subtitle()
            }
            Body()
        }
        """
        testFormatting(for: input, rule: .flattenNestedStacks)
    }

    func testKeepStacksWithDifferentSpacing() {
        let input = """
        VStack(spacing: 16) {
            VStack(spacing: 4) {
                Title()
                Subtitle()
            }
            Body()
        }
        """
        testFormatting(for: input, rule: .flattenNestedStacks)
    }

    func testKeepStacksWithDifferentAlignment() {
        let input = """
        VStack(alignment: .leading, spacing: 8) {
            VStack(spacing: 8) {
                Title()
                Subtitle()
            }
            Body()
        }
        """
        testFormatting(for: input, rule: .flattenNestedStacks)
    }

    func testKeepStacksOfDifferentKinds() {
        let input = """
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Title()
                Subtitle()
            }
            Body()
        }
        """
        testFormatting(for: input, rule: .flattenNestedStacks)
    }

    func testKeepInnerStackWithModifiers() {
        let input = """
        VStack(spacing: 8) {
            VStack(spacing: 8) {
                Title()
                Subtitle()
            }
            .padding()
            Body()
        }
        """
        testFormatting(for: input, rule: .flattenNestedStacks)
    }

    func testKeepInnerStackWithLocalDeclaration() {
        let input = """
        VStack(spacing: 8) {
            VStack(spacing: 8) {
                let title = "Title"
                Text(title)
            }
            Body()
        }
        """
        testFormatting(for: input, rule: .flattenNestedStacks)
    }

    func testKeepMergeThatWouldExceedTenChildren() {
        let input = """
        VStack(spacing: 8) {
            VStack(spacing: 8) {
                A()
                B()
                C()
            }
            D()
            E()
            F()
            G()
            H()
            I()
            J()
            K()
        }
        """
        testFormatting(for: input, rule: .flattenNestedStacks)
    }

    func testFlattenStackContainingConditional() {
        let input = """
        VStack(spacing: 8) {
            VStack(spacing: 8) {
                if showTitle {
                    Title()
                }
                Subtitle()
            }
            Body()
        }
        """
        let output = """
        VStack(spacing: 8) {
            if showTitle {
                Title()
            }
            Subtitle()
            Body()
        }
        """
        testFormatting(for: input, [output], rules: [.flattenNestedStacks, .indent])
    }
}
