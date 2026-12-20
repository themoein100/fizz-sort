//
//  HomeScene+SettingsTab.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import SpriteKit
import UIKit

extension HomeScene {

    // MARK: - Publication-Ready Game Settings

    func buildSettingsTab(in container: SKNode? = nil) {
        let target = container ?? contentLayer
        addTabArtwork(named: "settings_lab_bright", to: target)

        let contentTop = addHomeHeader(title: "GAME SETTINGS",
                                       eyebrow: "Preferences & Support",
                                       icon: "⚙︎",
                                       to: target)

        let width = min(size.width * 0.88, 350)
        var cursorY = contentTop - 8

        // ── 1. Sound & Sensory Section ────────────────────────────────────────
        let audioHeader = UIArt.caption("SOUND & SENSORY", fontSize: 11.5)
        audioHeader.position = CGPoint(x: size.width / 2, y: cursorY)
        audioHeader.zPosition = 3
        target.addChild(audioHeader)
        cursorY -= 24

        // Haptic Feedback Row
        let isHaptics = ProgressStore.shared.hapticsEnabled
        let hapticsRow = makeSettingRow(title: "HAPTIC FEEDBACK",
                                        detail: "Vibrations for pours & impacts",
                                        icon: UIArt.glyph(symbol: "iphone.radiowaves.left.and.right", side: 22),
                                        accent: Theme.aqua,
                                        width: width,
                                        height: 44,
                                        isOn: isHaptics)
        hapticsRow.name = "toggle_haptics_btn"
        hapticsRow.position = CGPoint(x: size.width / 2, y: cursorY)
        target.addChild(hapticsRow)
        cursorY -= 48

        // Sound Effects (SFX) Row
        let isSFX = ProgressStore.shared.sfxEnabled
        let sfxRow = makeSettingRow(title: "SOUND EFFECTS",
                                    detail: "Pours, pops, corks & splashes",
                                    icon: UIArt.glyph(symbol: "speaker.wave.2.fill", side: 22),
                                    accent: Theme.lime,
                                    width: width,
                                    height: 44,
                                    isOn: isSFX)
        sfxRow.name = "toggle_sfx_btn"
        sfxRow.position = CGPoint(x: size.width / 2, y: cursorY)
        target.addChild(sfxRow)
        cursorY -= 48

        // Music Row
        let isMusic = ProgressStore.shared.musicEnabled
        let musicRow = makeSettingRow(title: "AMBIENT MUSIC",
                                      detail: "Relaxing atmospheric soundtrack",
                                      icon: UIArt.glyph(symbol: "music.note", side: 22),
                                      accent: UIArt.Ink.gold,
                                      width: width,
                                      height: 44,
                                      isOn: isMusic)
        musicRow.name = "toggle_music_btn"
        musicRow.position = CGPoint(x: size.width / 2, y: cursorY)
        target.addChild(musicRow)
        cursorY -= 48

        // Push Notifications
        let notificationStatus = PushNotificationManager.shared.authorizationStatus
        let notificationsAllowed = notificationStatus == .authorized || notificationStatus == .provisional || notificationStatus == .ephemeral
        let notificationDetail: String
        let notificationTitle: String
        let notificationAction: String
        if notificationsAllowed {
            notificationDetail = "Game updates are enabled"
            notificationTitle = "NOTIFICATIONS ON"
            notificationAction = "Enabled"
        } else if notificationStatus == .denied {
            notificationDetail = "Tap to open iPhone notification settings"
            notificationTitle = "NOTIFICATIONS OFF"
            notificationAction = "Open"
        } else {
            notificationDetail = "Tap to choose whether to receive updates"
            notificationTitle = "NOTIFICATIONS"
            notificationAction = "Enable"
        }
        let notificationsRow = makeActionRow(title: notificationTitle,
                                             detail: notificationDetail,
                                             icon: UIArt.glyph(symbol: "bell.badge.fill", side: 22),
                                             accent: Theme.aqua,
                                             width: width,
                                             height: 44,
                                             badgeSymbol: notificationsAllowed ? "checkmark" : "chevron.right",
                                             actionText: notificationAction)
        notificationsRow.name = "notifications_settings_btn"
        notificationsRow.position = CGPoint(x: size.width / 2, y: cursorY)
        target.addChild(notificationsRow)
        cursorY -= 48

        // ── 2. Accessibility Section ──────────────────────────────────────────
        let accessHeader = UIArt.caption("ACCESSIBILITY & VISION", fontSize: 11.5)
        accessHeader.position = CGPoint(x: size.width / 2, y: cursorY)
        accessHeader.zPosition = 3
        target.addChild(accessHeader)
        cursorY -= 24

        // Color Assist Mode
        let isColorAssist = ProgressStore.shared.colorAssistEnabled
        let colorAssistRow = makeSettingRow(title: "COLOR ASSIST MODE",
                                            detail: "High-contrast patterns & identifiers",
                                            icon: UIArt.glyph(symbol: "eye.fill", side: 22),
                                            accent: Theme.cyan,
                                            width: width,
                                            height: 44,
                                            isOn: isColorAssist)
        colorAssistRow.name = "toggle_color_assist_btn"
        colorAssistRow.position = CGPoint(x: size.width / 2, y: cursorY)
        target.addChild(colorAssistRow)
        cursorY -= 48

        // ── 3. Support & Community Section ────────────────────────────────────
        let guideHeader = UIArt.caption("GUIDE & COMMUNITY", fontSize: 11.5)
        guideHeader.position = CGPoint(x: size.width / 2, y: cursorY)
        guideHeader.zPosition = 3
        target.addChild(guideHeader)
        cursorY -= 24

        // Replay Guide Button
        let tutorialRow = makeActionRow(title: "HOW TO PLAY GUIDE",
                                        detail: "Replay the bottle-sorting rules",
                                        icon: UIArt.sprite(UIArt.scroll, side: 26),
                                        accent: UIArt.Ink.gold,
                                        width: width,
                                        height: 44,
                                        badgeSymbol: "arrow.counterclockwise")
        tutorialRow.name = "replay_tutorial_btn"
        tutorialRow.position = CGPoint(x: size.width / 2, y: cursorY)
        target.addChild(tutorialRow)
        cursorY -= 48

        let shareRow = makeActionRow(title: "SHARE FIZZ SORT",
                                     detail: "Send the App Store link to friends",
                                     icon: UIArt.glyph(symbol: "square.and.arrow.up", side: 22),
                                     accent: Theme.aqua,
                                     width: width,
                                     height: 42,
                                     badgeSymbol: "arrow.up.right")
        shareRow.name = "share_app_btn"
        shareRow.position = CGPoint(x: size.width / 2, y: cursorY)
        target.addChild(shareRow)
        cursorY -= 48

        let privacyRow = makeActionRow(title: "AD PRIVACY CHOICES",
                                       detail: "Manage advertising privacy preferences",
                                       icon: UIArt.glyph(symbol: "hand.raised.fill", side: 22),
                                       accent: Theme.aqua,
                                       width: width,
                                       height: 42,
                                       badgeSymbol: "chevron.right")
        privacyRow.name = "privacy_choices_btn"
        privacyRow.position = CGPoint(x: size.width / 2, y: cursorY)
        target.addChild(privacyRow)
        cursorY -= 48

        let privacyPolicyRow = makeActionRow(title: "PRIVACY POLICY",
                                             detail: "Read how Fizz Sort handles your data",
                                             icon: UIArt.glyph(symbol: "doc.text.fill", side: 22),
                                             accent: UIArt.Ink.gold,
                                             width: width,
                                             height: 42,
                                             badgeSymbol: "arrow.up.right")
        privacyPolicyRow.name = "privacy_policy_btn"
        privacyPolicyRow.position = CGPoint(x: size.width / 2, y: cursorY)
        target.addChild(privacyPolicyRow)
        cursorY -= 48

        // ── 4. App Version Footer ─────────────────────────────────────────────
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        let footerText = "FIZZ SORT v\(version) (\(build)) • READY FOR APP STORE"
        let footer = UIArt.captionPill(footerText, fontSize: 9)
        footer.position = CGPoint(x: size.width / 2, y: cursorY)
        footer.zPosition = 3
        target.addChild(footer)
    }

    private func makeSettingRow(title: String,
                                detail: String,
                                icon: SKNode,
                                accent: SKColor,
                                width: CGFloat,
                                height: CGFloat = 46,
                                isOn: Bool) -> SKNode {
        let row = SKNode()
        let body = makeHomeCard(size: CGSize(width: width, height: height), cornerRadius: 15, accent: accent)
        row.addChild(body)

        icon.position = CGPoint(x: -width / 2 + 24, y: 0)
        icon.zPosition = 2
        row.addChild(icon)

        let heading = SKLabelNode(fontNamed: Theme.Font.display)
        heading.text = title
        heading.fontSize = 11.5
        heading.fontColor = UIArt.Ink.cream
        heading.horizontalAlignmentMode = .left
        heading.verticalAlignmentMode = .center
        heading.position = CGPoint(x: -width / 2 + 48, y: 7)
        heading.zPosition = 2
        row.addChild(heading)

        let description = SKLabelNode(fontNamed: Theme.Font.body)
        description.text = detail
        description.fontSize = 8.5
        description.fontColor = Theme.textDim
        description.horizontalAlignmentMode = .left
        description.verticalAlignmentMode = .center
        description.position = CGPoint(x: -width / 2 + 48, y: -9)
        description.zPosition = 2
        row.addChild(description)

        let toggle = makeToggle(isOn: isOn, color: accent)
        toggle.position = CGPoint(x: width / 2 - 28, y: 0)
        toggle.zPosition = 3
        row.addChild(toggle)

        return row
    }

    private func makeActionRow(title: String,
                               detail: String,
                               icon: SKNode,
                               accent: SKColor,
                               width: CGFloat,
                               height: CGFloat = 46,
                               badgeSymbol: String,
                               actionText: String? = nil) -> SKNode {
        let row = SKNode()
        let body = makeHomeCard(size: CGSize(width: width, height: height), cornerRadius: 15, accent: accent)
        row.addChild(body)

        icon.position = CGPoint(x: -width / 2 + 24, y: 0)
        icon.zPosition = 2
        row.addChild(icon)

        let heading = SKLabelNode(fontNamed: Theme.Font.display)
        heading.text = title
        heading.fontSize = 11.5
        heading.fontColor = UIArt.Ink.cream
        heading.horizontalAlignmentMode = .left
        heading.verticalAlignmentMode = .center
        heading.position = CGPoint(x: -width / 2 + 48, y: 7)
        heading.zPosition = 2
        row.addChild(heading)

        let description = SKLabelNode(fontNamed: Theme.Font.body)
        description.text = detail
        description.fontSize = 8.5
        description.fontColor = Theme.textDim
        description.horizontalAlignmentMode = .left
        description.verticalAlignmentMode = .center
        description.position = CGPoint(x: -width / 2 + 48, y: -9)
        description.zPosition = 2
        row.addChild(description)

        if let actionText {
            let action = SKLabelNode(fontNamed: Theme.Font.display)
            action.text = actionText
            action.fontSize = 9
            action.fontColor = accent
            action.horizontalAlignmentMode = .right
            action.verticalAlignmentMode = .center
            action.position = CGPoint(x: width / 2 - 14, y: 0)
            action.zPosition = 3
            row.addChild(action)
        } else {
            let arrow = UIArt.glyph(symbol: badgeSymbol, side: 18)
            arrow.position = CGPoint(x: width / 2 - 22, y: 0)
            arrow.zPosition = 3
            row.addChild(arrow)
        }

        return row
    }

    private func makeToggle(isOn: Bool, color: SKColor) -> SKNode {
        let toggle = SKNode()
        let track = SKShapeNode(rectOf: CGSize(width: 42, height: 22), cornerRadius: 11)
        track.fillColor = isOn ? color.withAlphaComponent(0.75) : Theme.ink.withAlphaComponent(0.85)
        track.strokeColor = isOn ? color : Theme.outline.withAlphaComponent(0.35)
        track.lineWidth = 1.4
        toggle.addChild(track)

        let thumb = SKShapeNode(circleOfRadius: 8)
        thumb.fillColor = UIArt.Ink.cream
        thumb.strokeColor = .clear
        thumb.position = CGPoint(x: isOn ? 10 : -10, y: 0)
        thumb.zPosition = 1
        toggle.addChild(thumb)
        return toggle
    }
}
