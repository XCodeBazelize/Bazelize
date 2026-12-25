//
//  Commands+GitHub.swift
//
//  The GitHub CLI's saved credentials.
//

import Foundation

extension Commands {
    /// The token `gh auth token` prints for the signed-in GitHub account.
    public static func githubAuthToken() async throws -> String {
        try await text("gh", ["auth", "token"])
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
