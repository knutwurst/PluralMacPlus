//
//  Donation.swift
//  PluralMac
//
//  Created by Knutwurst on 17.10.26.
//

import AppKit

/// PayPal link for Settings → About, the Help menu and the sidebar. Opens on click only, no nagging.
enum Donation {
    static let url = URL(string: "https://paypal.me/oliverkoester")!

    static let note = "Any amount helps, even a small one. Your support shows me that people use this project and motivates me to keep developing it."

    static func open() {
        NSWorkspace.shared.open(url)
    }
}
