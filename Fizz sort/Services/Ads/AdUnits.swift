//
//  AdUnits.swift
//  Fizz sort
//

import Foundation

/// The AdMob identifiers the app serves from.
///
/// Debug builds use Google's public test inventory; Release builds use the
/// production units from the gitignored Secrets.swift. Never test a development build against live ads.
enum AdUnits {

    /// App ID, which also has to be repeated in Info.plist under
    /// `GADApplicationIdentifier` — the SDK reads it from there on start and
    /// raises if the two disagree or it is missing.
    enum AppID {
        static let test = "ca-app-pub-3940256099942544~1458002511"
        static let production = Secrets.AdMob.appID
    }

    enum AppOpen {
        static let test = "ca-app-pub-3940256099942544/5575463023"
        static let production = Secrets.AdMob.appOpen
    }

    enum Interstitial {
        static let test = "ca-app-pub-3940256099942544/4411468910"
        static let production = Secrets.AdMob.interstitial
    }

    enum Rewarded {
        static let test = "ca-app-pub-3940256099942544/1712485313"
        static let production = Secrets.AdMob.rewarded
    }
}

/// What a player gets for watching a rewarded video.
/// Unrestricted: players can watch whenever they want with zero cooldown and no daily limits.
enum AdReward {
    static let coins = 12
}
