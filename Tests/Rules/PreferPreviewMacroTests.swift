//
//  PreferPreviewMacroTests.swift
//  SwiftFormatTests
//
//  Created by Miguel Jimenez on 2026-12-14.
//  Copyright © 2026 Nick Lockwood. All rights reserved.
//

import SwiftFormat
import XCTest

final class PreferPreviewMacroTests: XCTestCase {
    let options = FormatOptions(swiftVersion: "5.9")

    func testConvertsSimplePreviewProvider() {
        let input = """
        struct ProfileView_Previews: PreviewProvider {
            static var previews: some View {
                ProfileView(user: .mock)
            }
        }
        """
        let output = """
        #Preview {
            ProfileView(user: .mock)
        }
        """
        testFormatting(for: input, [output], rules: [.preferPreviewMacro, .indent], options: options)
    }

    func testConvertsPreviewWithModifiers() {
        let input = """
        struct ProfileView_Previews: PreviewProvider {
            static var previews: some View {
                ProfileView(user: .mock)
                    .padding()
                    .environment(\\.colorScheme, .dark)
            }
        }
        """
        let output = """
        #Preview {
            ProfileView(user: .mock)
                .padding()
                .environment(\\.colorScheme, .dark)
        }
        """
        testFormatting(for: input, [output], rules: [.preferPreviewMacro, .indent], options: options)
    }

    func testMovesDisplayNameToMacroName() {
        let input = """
        struct ProfileView_Previews: PreviewProvider {
            static var previews: some View {
                ProfileView(user: .mock)
                    .previewDisplayName("Logged in")
            }
        }
        """
        let output = """
        #Preview("Logged in") {
            ProfileView(user: .mock)
        }
        """
        testFormatting(for: input, [output], rules: [.preferPreviewMacro, .indent], options: options)
    }

    func testConvertsPreviewInsideIfDebugAndKeepsLeadingComment() {
        let input = """
        #if DEBUG
            // Previews for the profile screen
            private struct ProfileView_Previews: PreviewProvider {
                static var previews: some View {
                    ProfileView(user: .mock)
                }
            }
        #endif
        """
        let output = """
        #if DEBUG
            // Previews for the profile screen
            #Preview {
                ProfileView(user: .mock)
            }
        #endif
        """
        testFormatting(for: input, [output], rules: [.preferPreviewMacro, .indent], options: options)
    }

    func testConvertsMultiplePreviewProviders() {
        let input = """
        struct ProfileView_Previews: PreviewProvider {
            static var previews: some View {
                ProfileView(user: .mock)
            }
        }

        struct BadgeView_Previews: PreviewProvider {
            static var previews: some View {
                BadgeView(count: 3)
                    .previewDisplayName("Three")
            }
        }
        """
        let output = """
        #Preview {
            ProfileView(user: .mock)
        }

        #Preview("Three") {
            BadgeView(count: 3)
        }
        """
        testFormatting(for: input, [output], rules: [.preferPreviewMacro, .indent], options: options)
    }

    func testPreservesPreviewProviderBeforeSwift5_9() {
        let input = """
        struct ProfileView_Previews: PreviewProvider {
            static var previews: some View {
                ProfileView(user: .mock)
            }
        }
        """
        testFormatting(for: input, rule: .preferPreviewMacro, options: FormatOptions(swiftVersion: "5.8"))
    }

    func testPreservesPreviewWithGroup() {
        let input = """
        struct BadgeView_Previews: PreviewProvider {
            static var previews: some View {
                Group {
                    BadgeView(count: 0)
                    BadgeView(count: 99)
                }
            }
        }
        """
        testFormatting(for: input, rule: .preferPreviewMacro, options: options)
    }

    func testPreservesPreviewWithMultipleViews() {
        let input = """
        struct BadgeView_Previews: PreviewProvider {
            @ViewBuilder
            static var previews: some View {
                BadgeView(count: 0)
                BadgeView(count: 99)
            }
        }
        """
        testFormatting(for: input, rule: .preferPreviewMacro, options: options)
    }

    func testPreservesPreviewWithOtherPreviewModifiers() {
        let input = """
        struct BadgeView_Previews: PreviewProvider {
            static var previews: some View {
                BadgeView(count: 0)
                    .previewLayout(.sizeThatFits)
                    .previewDisplayName("Empty")
            }
        }
        """
        testFormatting(for: input, rule: .preferPreviewMacro, options: options)
    }

    func testPreservesPreviewWithNonLiteralDisplayName() {
        let input = """
        struct BadgeView_Previews: PreviewProvider {
            static var previews: some View {
                BadgeView(count: 0)
                    .previewDisplayName("Count \\(count)")
            }
        }
        """
        testFormatting(for: input, rule: .preferPreviewMacro, options: options)
    }

    func testPreservesPreviewProviderWithOtherMembers() {
        let input = """
        struct ProfileView_Previews: PreviewProvider {
            static let user: User = .mock

            static var previews: some View {
                ProfileView(user: user)
            }
        }
        """
        testFormatting(for: input, rule: .preferPreviewMacro, options: options)
    }

    func testPreservesPreviewProviderWithAttributesOrPublicACL() {
        let input = """
        @available(iOS 17, *)
        struct ProfileView_Previews: PreviewProvider {
            static var previews: some View {
                ProfileView(user: .mock)
            }
        }

        public struct BadgeView_Previews: PreviewProvider {
            public static var previews: some View {
                BadgeView(count: 0)
            }
        }
        """
        testFormatting(for: input, rule: .preferPreviewMacro, options: options)
    }

    func testPreservesPreviewProviderNestedInType() {
        let input = """
        enum Previews {
            struct ProfileView_Previews: PreviewProvider {
                static var previews: some View {
                    ProfileView(user: .mock)
                }
            }
        }
        """
        testFormatting(for: input, rule: .preferPreviewMacro, options: options)
    }

    func testPreservesPreviewProviderWithCommentOutsideBody() {
        let input = """
        struct ProfileView_Previews: PreviewProvider {
            /// The default preview
            static var previews: some View {
                ProfileView(user: .mock)
            }
        }
        """
        testFormatting(for: input, rule: .preferPreviewMacro, options: options)
    }
}
