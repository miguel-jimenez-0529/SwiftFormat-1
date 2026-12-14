//
//  RedundantAnyViewTests.swift
//  SwiftFormatTests
//
//  Created by Miguel Jimenez on 2026-12-14.
//  Copyright © 2024 Nick Lockwood. All rights reserved.
//

import XCTest
@testable import SwiftFormat

final class RedundantAnyViewTests: XCTestCase {
    func testRemoveAnyViewInIfElseBranches() {
        let input = """
        struct MyView: View {
            var body: some View {
                if isLoading {
                    AnyView(ProgressView())
                } else {
                    AnyView(ContentView())
                }
            }
        }
        """
        let output = """
        struct MyView: View {
            var body: some View {
                if isLoading {
                    ProgressView()
                } else {
                    ContentView()
                }
            }
        }
        """
        testFormatting(for: input, output, rule: .redundantAnyView)
    }

    func testRemoveAnyViewInSwitchCases() {
        let input = """
        struct MyView: View {
            var body: some View {
                switch state {
                case .loading:
                    AnyView(ProgressView())
                case let .loaded(items):
                    AnyView(ListView(items: items))
                }
            }
        }
        """
        let output = """
        struct MyView: View {
            var body: some View {
                switch state {
                case .loading:
                    ProgressView()
                case let .loaded(items):
                    ListView(items: items)
                }
            }
        }
        """
        testFormatting(for: input, output, rule: .redundantAnyView)
    }

    func testRemoveAnyViewWithModifiersAndErasingLabel() {
        let input = """
        struct MyView: View {
            var body: some View {
                AnyView(Text("foo"))
                    .padding()
                AnyView(erasing: Text("bar").bold())
            }
        }
        """
        let output = """
        struct MyView: View {
            var body: some View {
                Text("foo")
                    .padding()
                Text("bar").bold()
            }
        }
        """
        testFormatting(for: input, output, rule: .redundantAnyView)
    }

    func testRemoveAnyViewInViewBuilderPropertyAndFunction() {
        let input = """
        struct MyView: View {
            let title: String

            var body: some View {
                header
            }

            @ViewBuilder
            var header: some View {
                let subtitle = title.uppercased()
                AnyView(Text(title))
                AnyView(Text(subtitle))
            }

            @ViewBuilder
            func row(_ item: Item) -> some View {
                if let image = item.image {
                    AnyView(Image(image))
                }
            }
        }
        """
        let output = """
        struct MyView: View {
            let title: String

            var body: some View {
                header
            }

            @ViewBuilder
            var header: some View {
                let subtitle = title.uppercased()
                Text(title)
                Text(subtitle)
            }

            @ViewBuilder
            func row(_ item: Item) -> some View {
                if let image = item.image {
                    Image(image)
                }
            }
        }
        """
        testFormatting(for: input, output, rule: .redundantAnyView)
    }

    func testRemoveAnyViewInViewModifierBody() {
        let input = """
        struct MyModifier: ViewModifier {
            func body(content: Content) -> some View {
                AnyView(content.padding())
            }
        }
        """
        let output = """
        struct MyModifier: ViewModifier {
            func body(content: Content) -> some View {
                content.padding()
            }
        }
        """
        testFormatting(for: input, output, rule: .redundantAnyView)
    }

    func testRemoveMultilineAnyView() {
        let input = """
        struct MyView: View {
            var body: some View {
                AnyView(
                    VStack {
                        Text("foo")
                    }
                )
            }
        }
        """
        let output = """
        struct MyView: View {
            var body: some View {
                VStack {
                    Text("foo")
                }
            }
        }
        """
        testFormatting(for: input, [output], rules: [.redundantAnyView, .indent])
    }

    func testPreserveAnyViewWithReturnStatement() {
        let input = """
        struct MyView: View {
            var body: some View {
                if isLoading {
                    return AnyView(ProgressView())
                }
                return AnyView(ContentView())
            }
        }
        """
        testFormatting(for: input, rule: .redundantAnyView)
    }

    func testPreserveAnyViewWhenReturnTypeIsAnyView() {
        let input = """
        struct MyView: View {
            var body: some View {
                content
            }

            @ViewBuilder
            var content: AnyView {
                AnyView(Text("foo"))
            }

            func makeRow() -> AnyView {
                AnyView(Text("bar"))
            }
        }
        """
        testFormatting(for: input, rule: .redundantAnyView, exclude: [.redundantViewBuilder])
    }

    func testPreserveAnyViewOutsideViewBuilder() {
        let input = """
        struct MyView: View {
            var body: some View {
                content
            }

            var content: some View {
                if isLoading {
                    AnyView(ProgressView())
                } else {
                    AnyView(ContentView())
                }
            }

            func update() {
                AnyView(Text("foo"))
            }
        }

        struct NotAView {
            var body: some View {
                AnyView(Text("foo"))
            }
        }
        """
        testFormatting(for: input, rule: .redundantAnyView)
    }

    func testPreserveAnyViewInNestedClosuresAndExpressions() {
        let input = """
        struct MyView: View {
            var body: some View {
                VStack {
                    AnyView(Text("foo"))
                }
                ForEach(items) { item in
                    AnyView(Text(item.name))
                }
                let erased = AnyView(Text("bar"))
                erased
                AnyView(Text("baaz"))
            }
        }
        """
        let output = """
        struct MyView: View {
            var body: some View {
                VStack {
                    AnyView(Text("foo"))
                }
                ForEach(items) { item in
                    AnyView(Text(item.name))
                }
                let erased = AnyView(Text("bar"))
                erased
                Text("baaz")
            }
        }
        """
        testFormatting(for: input, output, rule: .redundantAnyView)
    }

    func testPreserveAnyViewWithComment() {
        let input = """
        struct MyView: View {
            var body: some View {
                AnyView(
                    // Erased to work around a compiler crash
                    Text("foo")
                )
            }
        }
        """
        testFormatting(for: input, rule: .redundantAnyView)
    }
}
